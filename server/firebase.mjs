// Optional development integration. Only a response from the configured
// Identity Toolkit project can identify the user. Never link by email.
export async function exchangeGoogle(token, {
  key=process.env.FIREBASE_WEB_API_KEY, send=fetch
}={}) {
  const fail=(status,message)=>Object.assign(new Error(message),{status});
  if(!key)throw fail(503,'Вход Google не настроен на сервере');
  if(typeof token!=='string'||token.length>12000||!/^[-\w]+\.[-\w]+\.[-\w]+$/.test(token))
    throw fail(400,'Некорректный токен');
  try {
    const response=await send('https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key='+encodeURIComponent(key),{
      method:'POST',headers:{'Content-Type':'application/json'},signal:AbortSignal.timeout(8500),
      body:JSON.stringify({postBody:new URLSearchParams({id_token:token,providerId:'google.com'}).toString(),
        requestUri:'http://localhost',returnSecureToken:true})
    });
    const data=await response.json();
    if(!response.ok||data.needConfirmation||data.providerId!=='google.com'||!data.idToken||typeof data.localId!=='string'||!data.localId)
      throw fail(401,'Не удалось подтвердить аккаунт Google');
    return data.localId;
  }catch(e){
    if(e.status===401)throw e;
    throw fail(503,'Сервис входа временно недоступен');
  }
}
