const fs=require('node:fs');const os=require('node:os');const path=require('node:path');const stash=require('./index.js');
(async()=>{const h=await stash.health();if(!h.ok)throw new Error('health not ok');
const text='stash-sdk smoke javascript '+Date.now();const file=new File([text],'smoke.txt',{type:'text/plain'});
const res=await stash.upload(file,{expiry:'5m'});try{const dl=await stash.download(res.id);const got=Buffer.from(await dl.blob.arrayBuffer()).toString();if(got!==text)throw new Error('download mismatch: '+got);console.log('OK javascript',res.id);}finally{await stash.remove(res.id,res.delete_token);}})().catch(e=>{console.error(e);process.exit(1);});
