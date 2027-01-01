import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { readFileSync } from 'node:fs';
import { chromium } from 'playwright-core';
import { png, jpeg, webp, animatedPng, animatedWebp, largePng, oversizedPixelPng } from './synthetic_repository_images.mjs';
const server=createServer((req,res)=>{
  if(req.url==='/fixture.js'){res.setHeader('Content-Type','application/javascript');return res.end(readFileSync('apps/admin_flutter/build/media-regression/fixture.js'));}
  if(req.url==='/jpeg')return res.end(jpeg);
  if(req.url==='/webp')return res.end(webp);
  if(req.url==='/animated-png')return res.end(animatedPng);
  if(req.url==='/animated-webp')return res.end(animatedWebp);
  if(req.url==='/large-png')return res.end(largePng());
  if(req.url==='/oversized-pixels')return res.end(oversizedPixelPng());
  if(/^\/png\/\d+$/.test(req.url)){const i=Number(req.url.split('/').at(-1));if(i<236)return res.end(png(i));}
  return res.end('<!doctype html><pre id="out"></pre><script defer src="/fixture.js"></script>');
});
await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
let browser;
try{
  browser=await chromium.launch(process.env.CHROME_BIN?{executablePath:process.env.CHROME_BIN}:{channel:'chrome'});
  const base='http://127.0.0.1:'+server.address().port+'/';
  async function run(mode,expected,init){
    const context=await browser.newContext();
    try{
      if(init)await context.addInitScript(init);
      const page=await context.newPage();
      await page.goto(base+'?mode='+mode);
      await page.waitForFunction(()=>document.querySelector('#out').textContent.length>0,null,{timeout:90000});
      const result=await page.locator('#out').textContent();
      console.log(result);
      assert.equal(result,expected);
    }finally{await context.close();}
  }
  await run('normal','WEB IMAGE VALIDATION PASS: 236 exact PNGs, progress, JPG/WebP/APNG/animated WebP, ZIP/pixel bounds, corruption/truncation/missing');
  await run('fallback-animation','WEB MEDIA ANIMATION FALLBACK PASS',()=>{delete globalThis.ImageDecoder;});
  await run('timeout-bitmap','WEB MEDIA TIMEOUT CLOSE PASS timeout-bitmap',()=>{
    globalThis.__lateClosed=0;
    globalThis.createImageBitmap=()=>new Promise(resolve=>setTimeout(()=>resolve({width:96,height:96,close(){globalThis.__lateClosed++;}}),15200));
  });
  await run('timeout-animation','WEB MEDIA TIMEOUT CLOSE PASS timeout-animation',()=>{
    globalThis.__lateClosed=0;globalThis.__decoderClosed=0;
    Object.defineProperty(globalThis,'ImageDecoder',{configurable:true,value:class {
      static isTypeSupported(){return Promise.resolve(true);}
      constructor(){this.tracks={ready:Promise.resolve(),selectedTrack:{frameCount:2}};}
      decode(){return new Promise(resolve=>setTimeout(()=>resolve({complete:true,image:{displayWidth:64,displayHeight:48,close(){globalThis.__lateClosed++;}}}),15200));}
      close(){globalThis.__decoderClosed++;}
    }});
  });
}finally{await browser?.close();server.close();}
