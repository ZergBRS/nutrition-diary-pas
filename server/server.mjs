import {exchangeGoogle} from './firebase.mjs';
import { analyze } from './ai.mjs';
import http from 'node:http';
import { DatabaseSync } from 'node:sqlite';
import { randomBytes, randomUUID, scrypt as scryptCallback, timingSafeEqual, createHash } from 'node:crypto';
import { promisify } from 'node:util';
import { mkdirSync } from 'node:fs';
import { dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { WebSocketServer, WebSocket } from 'ws';
const scrypt = promisify(scryptCallback);
const fail = (status, message) => Object.assign(new Error(message), { status });
const hashToken = token => createHash('sha256').update(token).digest('hex');
const validId = value => typeof value === 'string' && /^[a-zA-Z0-9_-]{1,80}$/.test(value);
const text = (v, min, max) => typeof v === 'string' && v.trim().length >= min && v.trim().length <= max;
const number = (v, max) => typeof v === 'number' && Number.isFinite(v) && v >= 0 && v <= max;
const date = value => typeof value === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(value) && !Number.isNaN(Date.parse(value)) && new Date(value).toISOString().slice(0,10) === value;

export async function createServer({ dbPath = './data/diary.sqlite', demo = false } = {}) {
  if (dbPath !== ':memory:') mkdirSync(dirname(dbPath), { recursive: true });
  const db = new DatabaseSync(dbPath);
  db.exec(`PRAGMA journal_mode=WAL; PRAGMA foreign_keys=ON;
    CREATE TABLE IF NOT EXISTS users(id TEXT PRIMARY KEY, email TEXT UNIQUE NOT NULL, name TEXT NOT NULL, salt TEXT NOT NULL, hash TEXT NOT NULL);
    CREATE TABLE IF NOT EXISTS sessions(token TEXT PRIMARY KEY, userId TEXT REFERENCES users(id), expires INTEGER NOT NULL);
    CREATE TABLE IF NOT EXISTS entries(userId TEXT NOT NULL REFERENCES users(id), id TEXT NOT NULL, payload TEXT NOT NULL, PRIMARY KEY(userId,id));
    CREATE TABLE IF NOT EXISTS goals(userId TEXT PRIMARY KEY REFERENCES users(id), payload TEXT NOT NULL);
    CREATE TABLE IF NOT EXISTS receipts(userId TEXT NOT NULL, opId TEXT NOT NULL, signature TEXT NOT NULL, PRIMARY KEY(userId,opId));`);
  const sockets = new WebSocketServer({ noServer: true, maxPayload: 4096 });
  const attempts = new Map();
  const defaults = { calories: 2200, protein: 120, fat: 70, carbs: 270 };
  async function register(email, password, name) {
    const salt = randomBytes(16).toString('hex');
    const hash = (await scrypt(password, salt, 64)).toString('hex');
    const id = randomUUID();
    try { db.prepare('INSERT INTO users VALUES(?,?,?,?,?)').run(id, email, name, salt, hash); }
    catch (e) { if (String(e).includes('UNIQUE')) throw fail(409, 'Этот email уже зарегистрирован'); throw e; }
    db.prepare('INSERT INTO goals VALUES(?,?)').run(id, JSON.stringify(defaults));
    return { id, email, name };
  }
  function authenticate(token) {
    if (!token) throw fail(401, 'Требуется вход в аккаунт');
    const u = db.prepare('SELECT users.id,users.email,users.name,sessions.expires FROM sessions JOIN users ON users.id=sessions.userId WHERE token=? AND expires>?').get(hashToken(token), Date.now());
    if (!u) throw fail(401, 'Сессия истекла. Войдите снова');
    return u;
  }
  function notify(userId) {
    for (const ws of sockets.clients) if (ws.userId === userId && ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify({ type: 'diary.changed' }));
  }
  if (demo && !db.prepare('SELECT id FROM users WHERE email=?').get('demo@lab.local')) {
    const u = await register('demo@lab.local', 'Diary2026', 'Антон');
    const today = new Date().toLocaleDateString('sv-SE', {timeZone:'Europe/Moscow'});
    for (const [name,calories,protein,fat,carbs,meal] of [
      ['Овсяная каша с бананом',340,12,8,55,'Завтрак'],['Курица с рисом',520,42,12,61,'Обед'],['Греческий йогурт',150,15,5,12,'Перекус']
    ]) {
      const id = randomUUID();
      db.prepare('INSERT INTO entries VALUES(?,?,?)').run(u.id,id,JSON.stringify({ id, name, calories, protein, fat, carbs, meal, date:today, updatedAt:Date.now() }));
    }
  }
  const server = http.createServer(async (req, res) => {
    function respond(status, body) {
      res.writeHead(status, { 'Content-Type':'application/json; charset=utf-8', 'Cache-Control':'no-store' });
      res.end(JSON.stringify(body));
    }
    async function body(max=16384) {
      req.setEncoding("utf8");
      let raw = ''; let size = 0;
      for await (const chunk of req) { size += Buffer.byteLength(chunk); if (size > max) throw fail(413,'Слишком большой запрос'); raw += chunk; }
      try { return JSON.parse(raw || '{}'); } catch { throw fail(400,'Некорректный JSON'); }
    }
    try {
      const path = new URL(req.url, 'http://localhost').pathname;
      if (path === '/health' && req.method === 'GET') return respond(200,{ status:'ok' });
      if (path.startsWith('/auth/') && req.method === 'POST') {
        const key = req.socket.remoteAddress;
        let limit = attempts.get(key);
        if (!limit || limit.until < Date.now()) { limit = { count:0,until:Date.now()+60000 }; attempts.set(key,limit); }
        if (++limit.count > 30) throw fail(429,'Слишком много попыток. Подождите минуту');
        const b = await body();
        let u,created=false;
        if(path==='/auth/google'){
          const uid=await exchangeGoogle(b.idToken);
          // Reserved namespace. A local account cannot claim this identity.
          const alias=hashToken(uid)+'@firebase.invalid';
          u=db.prepare('SELECT id,email,name FROM users WHERE email=?').get(alias);
          if(!u){
            u=await register(alias,randomBytes(40).toString('hex'),'');
            created=true;
          }
        }else{
          if (!text(b.email,3,100) || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(b.email) || !text(b.password,8,128)) throw fail(400,'Укажите email и пароль от 8 до 128 символов');
          const email = b.email.trim().toLowerCase();
          if(email.endsWith('@firebase.invalid')) throw fail(400,'Укажите другой адрес');
          if (path === '/auth/register') {
            if (b.name && !text(b.name,1,60)) throw fail(400,'Укажите имя от 1 до 60 символов');
            u = await register(email,b.password,b.name?.trim() || '');
            created=true;
          } else if (path === '/auth/login') {
            const row = db.prepare('SELECT * FROM users WHERE email=?').get(email);
            const computed = await scrypt(b.password,row?.salt || 'dummy',64);
            if (!row || !timingSafeEqual(computed,Buffer.from(row.hash,'hex'))) throw fail(401,'Неверный email или пароль');
            u = { id:row.id,email:row.email,name:row.name };
          } else throw fail(404,'Маршрут не найден');
        }
        const token = randomBytes(32).toString('hex');
        db.prepare('INSERT INTO sessions VALUES(?,?,?)').run(hashToken(token),u.id,Date.now()+7*86400000);
        return respond(created ? 201 : 200,{ token,user:u,created });
      }
      const token = req.headers.authorization?.replace(/^Bearer /,'');
      const u = authenticate(token);
      if(path==='/ai' && req.method==='POST'){
        const id='ai:'+u.id;
        for(const [bucket,max] of [[id,10],['ai:global',30]]){
          let slot=attempts.get(bucket);
          if(!slot||slot.until<Date.now()){slot={count:0,until:Date.now()+60000};attempts.set(bucket,slot);}
          if(++slot.count>max)throw fail(429,'Слишком много запросов. Подождите минуту');
        }
        return respond(200,await analyze(await body(4000100)));
      }
      if (path === '/auth/logout' && req.method === 'DELETE') {
        db.prepare('DELETE FROM sessions WHERE token=?').run(hashToken(token));
        for (const ws of sockets.clients) if (ws.tokenHash === hashToken(token)) ws.close(1008,'Logged out');
        return respond(200,{ ok:true });
      }
      if (path === '/diary' && req.method === 'GET') {
        return respond(200, { entries: db.prepare('SELECT payload FROM entries WHERE userId=?').all(u.id).map(r=>JSON.parse(r.payload)), goals: JSON.parse(db.prepare('SELECT payload FROM goals WHERE userId=?').get(u.id).payload) });
      }
      const entryId = path.match(/^\/entries\/([a-zA-Z0-9_-]{1,80})$/)?.[1];
      if ((entryId && ['PUT','DELETE'].includes(req.method)) || (path === '/goals' && req.method === 'PUT')) {
        const opId = req.headers['idempotency-key'];
        if (!validId(opId)) throw fail(400,'Нужен Idempotency-Key');
        const b = req.method === 'DELETE' ? {} : await body();
        const signature = createHash('sha256').update(JSON.stringify([req.method,path,b])).digest('hex');
        const receipt = db.prepare('SELECT signature FROM receipts WHERE userId=? AND opId=?').get(u.id,opId);
        if (receipt) { if (receipt.signature !== signature) throw fail(409,'Ключ уже использован для другого запроса'); return respond(200,{ ok:true, replay:true }); }
        if (req.method === 'PUT') {
          const maxCal = path === '/goals' ? 10000 : 100000;
          if (!number(b.calories,maxCal) || !number(b.protein,10000) || !number(b.fat,10000) || !number(b.carbs,10000)) throw fail(400,'Пищевая ценность должна быть неотрицательной');
          if (path === '/goals' && (b.calories < 1 || b.protein < 1 || b.fat < 1 || b.carbs < 1)) throw fail(400,'Дневные нормы должны быть больше нуля');
          if (entryId && (!text(b.name,1,100) || !date(b.date) || !['Завтрак','Обед','Ужин','Перекус'].includes(b.meal))) throw fail(400,'Проверьте название, дату и приём пищи');
        }
        db.exec('BEGIN IMMEDIATE');
        try {
          if (entryId) {
            if (req.method === 'DELETE') db.prepare('DELETE FROM entries WHERE userId=? AND id=?').run(u.id,entryId);
            else { const e={ id:entryId,name:b.name.trim(),date:b.date,meal:b.meal,calories:b.calories,protein:b.protein,fat:b.fat,carbs:b.carbs,updatedAt:Date.now() }; db.prepare('INSERT INTO entries VALUES(?,?,?) ON CONFLICT(userId,id) DO UPDATE SET payload=excluded.payload').run(u.id,entryId,JSON.stringify(e)); }
          } else db.prepare('UPDATE goals SET payload=? WHERE userId=?').run(JSON.stringify({calories:b.calories,protein:b.protein,fat:b.fat,carbs:b.carbs}),u.id);
          db.prepare('INSERT INTO receipts VALUES(?,?,?)').run(u.id,opId,signature);
          db.exec('COMMIT');
        } catch(e) { db.exec('ROLLBACK'); throw e; }
        notify(u.id);
        return respond(200,{ok:true});
      }
      throw fail(404,'Маршрут не найден');
    } catch(e) {
      if (!e.status) console.error(e);
      respond(e.status || 500,{error:e.status ? e.message : 'Ошибка сервера. Повторите позже'});
    }
  });
  server.requestTimeout = 15000;
  server.on('upgrade',(req,socket,head)=> {
    try {
      if (new URL(req.url,'http://localhost').pathname !== '/events') throw fail(404,'Not found');
      const token = req.headers.authorization?.replace(/^Bearer /,'');
      const u = authenticate(token);
      sockets.handleUpgrade(req,socket,head,ws=> { ws.userId=u.id; ws.tokenHash=hashToken(token); ws.expires=u.expires; ws.alive=true; ws.on('pong',()=>ws.alive=true); ws.send(JSON.stringify({type:'connected'})); sockets.emit('connection',ws,req); });
    } catch { socket.write('HTTP/1.1 401 Unauthorized\r\nConnection: close\r\n\r\n'); socket.destroy(); }
  });
  const heartbeat = setInterval(()=> {
    for (const ws of sockets.clients) { if (!ws.alive || ws.expires < Date.now()) ws.terminate(); else { ws.alive=false; ws.ping(); } }
    for (const [key,limit] of attempts) if (limit.until < Date.now()) attempts.delete(key);
    db.prepare('DELETE FROM sessions WHERE expires<?').run(Date.now());
  },30000);
  heartbeat.unref();
  async function close() { clearInterval(heartbeat); for (const ws of sockets.clients) ws.terminate(); await new Promise(r=>server.close(r)); sockets.close(); db.close(); }
  return { server, close };
}
if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  const app = await createServer({dbPath:process.env.DB_PATH || './data/diary.sqlite',demo:process.argv.includes('--demo')});
  app.server.listen(Number(process.env.PORT || 3001),process.env.HOST || '0.0.0.0',()=>console.log('Diary server: http://localhost:'+(process.env.PORT || 3001)));
  for (const signal of ['SIGINT','SIGTERM']) process.on(signal,async()=> { await app.close(); process.exit(0); });
}
