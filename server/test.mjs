import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { once } from 'node:events';
import { WebSocket } from 'ws';
import { createServer } from './server.mjs';

test('REST, authorization, persistence, idempotency and scoped WebSocket events',async t=> {
  const dir=mkdtempSync(join(tmpdir(),'diary-lab2-'));
  let app=await createServer({dbPath:join(dir,'test.sqlite')});
  await new Promise(r=>app.server.listen(0,'127.0.0.1',r));
  let base='http://127.0.0.1:'+app.server.address().port;
  const request=async(method,path,body,token,key)=> {
    const headers={'Content-Type':'application/json'};
    if(token) headers.Authorization='Bearer '+token;
    if(key) headers['Idempotency-Key']=key;
    const response=await fetch(base+path,{method,headers,body:body===undefined ? undefined : JSON.stringify(body)});
    return {status:response.status,body:await response.json()};
  };
  let a,b,second;
  const food={name:'Овсяная каша',date:'2026-10-14',meal:'Завтрак',calories:340,protein:12,fat:8,carbs:55};
  let wsA,wsB;
  try {
    await t.test('register, login and validation',async()=> {
      a=(await request('POST','/auth/register',{email:'a@example.test',password:'Password1',name:'Антон'})).body;
      b=(await request('POST','/auth/register',{email:'b@example.test',password:'Password2',name:'Мария'})).body;
      assert.ok(a.token && b.token);
      assert.equal((await request('POST','/auth/register',{email:'a@example.test',password:'Password1',name:'Антон'})).status,409);
      assert.equal((await request('POST','/auth/login',{email:'a@example.test',password:'WrongPass'})).status,401);
      second=(await request('POST','/auth/login',{email:'a@example.test',password:'Password1'})).body;
      assert.notEqual(second.token,a.token);
      assert.equal((await request('GET','/diary')).status,401);
      assert.equal((await request('PUT','/entries/food-1',{...food,calories:-1},a.token,'invalid-op')).status,400);
      assert.equal((await request('PUT','/entries/food-1',{...food,date:'2026-02-31'},a.token,'invalid-date')).status,400);
    });
    await t.test('WebSocket requires authentication and isolates accounts',async()=> {
      wsA=new WebSocket(base.replace('http','ws')+'/events',{headers:{Authorization:'Bearer '+second.token}});
      wsB=new WebSocket(base.replace('http','ws')+'/events',{headers:{Authorization:'Bearer '+b.token}});
      await Promise.all([once(wsA,'open'),once(wsB,'open')]);
      let foreignEvents=0; wsB.on('message',raw=> {if(JSON.parse(raw).type==='diary.changed') foreignEvents++});
      const event=new Promise((resolve,reject)=> {const timeout=setTimeout(()=>reject(new Error('No realtime event')),2000);wsA.on('message',raw=>{if(JSON.parse(raw).type==='diary.changed'){clearTimeout(timeout);resolve()}})});
      assert.equal((await request('PUT','/entries/food-1',food,a.token,'create-op')).status,200);
      await event;
      assert.equal(foreignEvents,0);
      const unauthorized=new WebSocket(base.replace('http','ws')+'/events');
      await new Promise(resolve=>unauthorized.on('error',resolve));
    });
    await t.test('CRUD and duplicate retries do not resurrect or duplicate records',async()=> {
      assert.equal((await request('PUT','/entries/food-1',food,a.token,'create-op')).body.replay,true);
      assert.equal((await request('GET','/diary',undefined,a.token)).body.entries.length,1);
      assert.equal((await request('PUT','/entries/food-1',{...food,calories:400},a.token,'create-op')).status,409);
      assert.equal((await request('PUT','/entries/food-1',{...food,calories:400},a.token,'edit-op')).status,200);
      assert.equal((await request('GET','/diary',undefined,second.token)).body.entries[0].calories,400);
      assert.equal((await request('DELETE','/entries/food-1',undefined,a.token,'delete-op')).status,200);
      await request('PUT','/entries/food-1',food,a.token,'create-op');
      assert.equal((await request('GET','/diary',undefined,a.token)).body.entries.length,0);
      await request('DELETE','/entries/food-1',undefined,a.token,'delete-op');
      assert.equal((await request('GET','/diary',undefined,a.token)).body.entries.length,0);
    });
    await t.test('separate data for each account including equal record IDs',async()=> {
      await request('PUT','/entries/same-id',food,a.token,'a-save');
      await request('PUT','/entries/same-id',{...food,name:'Йогурт'},b.token,'b-save');
      assert.equal((await request('GET','/diary',undefined,b.token)).body.entries[0].name,'Йогурт');
      await request('DELETE','/entries/same-id',undefined,b.token,'b-delete');
      assert.equal((await request('GET','/diary',undefined,a.token)).body.entries[0].name,'Овсяная каша');
      const goals={calories:2500,protein:130,fat:80,carbs:300};
      assert.equal((await request('PUT','/goals',goals,a.token,'goals-op')).status,200);
      assert.deepEqual((await request('GET','/diary',undefined,second.token)).body.goals,goals);
      assert.equal((await request('GET','/diary',undefined,b.token)).body.goals.calories,2200);
    });
    await t.test('data and sessions survive a server restart',async()=> {
      wsA.terminate();wsB.terminate();
      await app.close();
      app=await createServer({dbPath:join(dir,'test.sqlite')});
      await new Promise(r=>app.server.listen(0,'127.0.0.1',r));
      base='http://127.0.0.1:'+app.server.address().port;
      const diary=await request('GET','/diary',undefined,a.token);
      assert.equal(diary.status,200);assert.equal(diary.body.entries.length,1);assert.equal(diary.body.goals.calories,2500);
    });
    await t.test('logout revokes a session while another device remains signed in',async()=> {
      assert.equal((await request('DELETE','/auth/logout',undefined,a.token)).status,200);
      assert.equal((await request('GET','/diary',undefined,a.token)).status,401);
      assert.equal((await request('GET','/diary',undefined,second.token)).status,200);
    });
  } finally { wsA?.terminate();wsB?.terminate();await app.close();rmSync(dir,{recursive:true,force:true}); }
});

import {analyze} from './ai.mjs';
test('AI gateway only transmits the requested input and validates estimates',async()=>{
 const example={calories:113,protein:4,fat:3,carbs:17.5,iron:0.6,fiber:2,vitaminC:null,advice:'Чай'};
 for(const [request,answer] of [
   [{action:'identify',photo:'data:image/jpeg;base64,/9j/2Q=='},{name:'Каша'}],
   [{action:'estimate',text:'Каша',photo:'private'},example],
   [{action:'consult',text:'Как приготовить кашу?'},{answer:'Варите на слабом огне.'}]
 ]){
  const send=async(url,options)=>{
   assert.equal(url,'https://api.openai.com/v1/responses');
   const body=JSON.parse(options.body);
   assert.equal(body.store,false);
   assert.equal(body.text.format.name,request.action);
   assert.ok(!options.body.includes('private'));
   return {ok:true,json:async()=>({output:[{content:[{type:'output_text',text:JSON.stringify(answer)}]}]})};
  };
  assert.deepEqual(await analyze(request,{key:'mock',send}),answer);
 }
 await assert.rejects(analyze({action:'estimate',text:'Каша'},{key:''}),{status:503});
 await assert.rejects(analyze({action:'identify',photo:'https://example.com'},{key:'mock'}),{status:400});
 await assert.rejects(analyze({action:'estimate',text:'Каша'},{key:'mock',send:async()=>({ok:true,json:async()=>({output:[{content:[{type:'output_text',text:'{}'}]}]})})}),{status:502});
});
test('AI endpoint requires authentication',async t=>{
 const app=await createServer({dbPath:':memory:'});
 t.after(()=>app.close());
 await new Promise(r=>app.server.listen(0,'127.0.0.1',r));
 const r=await fetch('http://127.0.0.1:'+app.server.address().port+'/ai',{method:'POST',body:'{}'});
 assert.equal(r.status,401);
});

import {exchangeGoogle} from './firebase.mjs';
test('Local registration requires no personal profile and accepts a repeat login',async t=>{
 const app=await createServer({dbPath:':memory:'});
 t.after(()=>app.close());
 await new Promise(r=>app.server.listen(0,'127.0.0.1',r));
 const post=async(path,email='guest@example.test')=>fetch('http://127.0.0.1:'+app.server.address().port+'/auth/'+path,{method:'POST',body:JSON.stringify({email,password:'TestPassword123'})});
 const first=await (await post('register')).json();
 assert.equal(first.created,true);
 assert.equal(first.user.name,'');
 const second=await (await post('login')).json();
 assert.equal(second.created,false);
 assert.equal(second.user.id,first.user.id);
 assert.equal((await post('register','abc@firebase.invalid')).status,400);
});
test('Google login rejects unconfirmed identities and disabled configuration',async()=>{
 const token='part.part.part';
 await assert.rejects(exchangeGoogle(token,{key:''}),{status:503});
 const opts=data=>({key:'test',send:async()=>({ok:true,json:async()=>data})});
 const data={providerId:'google.com',localId:'u1',idToken:'test'};
 assert.equal(await exchangeGoogle(token,opts(data)),'u1');
 await assert.rejects(exchangeGoogle(token,opts({...data,needConfirmation:true})),{status:401});
 await assert.rejects(exchangeGoogle(token,opts({...data,providerId:'password'})),{status:401});
});
