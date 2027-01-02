import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { createReadStream } from 'node:fs';
import { readFile, stat } from 'node:fs/promises';
import { createServer } from 'node:http';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { png } from './synthetic_repository_images.mjs';
import { chromium } from 'playwright-core';
import { readOfflineContent, readOfflineString } from './offline-storage-reader.mjs';

const webRoot = fileURLToPath(new URL('../../apps/admin_flutter/build/web/', import.meta.url));
const starterRoot = fileURLToPath(new URL('../../apps/site/themes/asan-starter/assets/', import.meta.url));
const mockRepo = '/repos/test-owner/synthetic-large-theme';
const exactRef = 'fixture-v1';
const mime = { '.html':'text/html; charset=utf-8', '.js':'application/javascript', '.json':'application/json', '.wasm':'application/wasm' };
const sha256 = data => createHash('sha256').update(data).digest('hex');

function makeFixture() {
  const files=new Map(); const images=[];
  for(let i=0;i<236;i++) {
    const src=`/media/${(i+1).toString(16).padStart(8,'0')}.png`;
    const bytes=png(i); files.set(src.slice(1),bytes); images.push({src,alt:`Image ${i+1}`});
  }
  const native={
    site:{name:'Synthetic large site',language:'en',direction:'ltr',logo:'/images/fixture-logo.png',links:[{label:'Example link',handle:'example',url:'https://example.test/contact',icon:'link'}]},
    pages:[0,1].map(i=>({id:`page-${i}`,slug:`page-${i}`,title:`Synthetic page ${i}`,published:true,description:{source:'manual',value:''},blocks:[{type:'gallery',placementId:`gallery-${i}`,layout:'grid',images:images.slice(i*8,(i+1)*8)}]})),
    collections:[{id:'projects',slug:'projects',routeBase:'projects',name:'Synthetic projects',kind:'content',listLayout:'grid',loading:'show-more',fields:[{id:'gallery',type:'gallery',label:'Gallery',maxItems:20}]}],
    items:Array.from({length:20},(_,i)=>({id:`item-${i}`,collectionId:'projects',slug:`item-${i}`,title:`Synthetic item ${i}`,published:true,description:{source:'manual',value:''},coverImage:images[16+i*11],values:{gallery:images.slice(17+i*11,27+i*11)}})),
  };
  files.set('static/images/fixture-logo.png',png(300));
  files.set('theme.json',Buffer.from(JSON.stringify({id:'corporate',name:'Synthetic large theme',version:'1.0.0',studioContractVersion:'1',sample:'data/fixture.json'})));
  files.set('hugo.json',Buffer.from(JSON.stringify({baseURL:'/',disableKinds:['taxonomy','term','RSS','sitemap','404']})));
  files.set('data/fixture.json',Buffer.from(JSON.stringify(native)));
  const layout='<!doctype html><html><head><title>{{ .Title }}</title></head><body>{{ with resources.Get "studio.json" }}{{ $site := (transform.Unmarshal .).site }}<h1>{{ $site.name }}</h1>{{ range $site.links }}<a href="{{ .url }}">{{ .label }}</a>{{ end }}{{ end }}</body></html>';
  for(const name of ['index.html','page/single.html','item/single.html','collection/single.html'])files.set(`layouts/${name}`,Buffer.from(layout));
  assert.ok([...files.values()].reduce((n,b)=>n+b.length,0)>5*1024*1024);
  return {files,native};
}
function readZip(bytes) {
  const files=new Map();
  for(let offset=0;offset+30<=bytes.length && bytes.readUInt32LE(offset)===0x04034b50;) {
    assert.equal(bytes.readUInt16LE(offset+8),0);const size=bytes.readUInt32LE(offset+18);
    const n=bytes.readUInt16LE(offset+26),extra=bytes.readUInt16LE(offset+28),start=offset+30;
    const name=bytes.toString('utf8',start,start+n);const data=start+n+extra;
    files.set(name,bytes.subarray(data,data+size));offset=data+size;
  }
  return files;
}

test('Flutter Web repository UI imports large site, edits, reloads, previews and exports', {timeout:600_000}, async t=>{
  const fixture=makeFixture();
  const blobs=new Map();const tree=[];
  function updateFile(name,bytes) {
    const prior=tree.findIndex(x=>x.path===name);if(prior>=0)tree.splice(prior,1);
    if(bytes==null)return;
    const sha=createHash('sha1').update(`blob ${bytes.length}\0`).update(bytes).digest('hex');blobs.set(sha,bytes);tree.push({path:name,type:'blob',sha,size:bytes.length});
  }
  for(const [name,bytes] of fixture.files)updateFile(name,bytes);
  const server=createServer(async(req,res)=>{
    const {pathname}=new URL(req.url,'http://localhost');
    const file=path.resolve(webRoot,'.'+(pathname==='/'?'/index.html':pathname));
    try { if(!file.startsWith(webRoot)||!(await stat(file)).isFile())throw Error('missing');res.setHeader('Content-Type',mime[path.extname(file)]??'application/octet-stream');createReadStream(file).pipe(res); } catch {res.writeHead(404).end();}
  });
  await new Promise(r=>server.listen(0,'127.0.0.1',r));t.after(()=>server.close());
  const browser=await chromium.launch(process.env.CHROME_BIN?{executablePath:process.env.CHROME_BIN}:{channel:'chrome'});t.after(()=>browser.close());
  const context=await browser.newContext({viewport:{width:1440,height:1000},colorScheme:'light',acceptDownloads:true});t.after(()=>context.close());
  await context.addInitScript(()=>{if(!localStorage.getItem('flutter.studio-locale-v1'))localStorage.setItem('flutter.studio-locale-v1',JSON.stringify('en'));});
  await context.route('https://fonts.gstatic.com/**',r=>r.fulfill({status:404}));
  const requests=[];
  // The official starter requests below are also routed to staged public files. Avoid unrelated network access in CI.

  await context.route('https://api.github.com/**',async route=>{
    const url=new URL(route.request().url()), method=route.request().method();
    const headers={'access-control-allow-origin':'*','access-control-allow-methods':'GET,OPTIONS','access-control-allow-headers':'accept,x-github-api-version,content-type'};
    if(method==='OPTIONS')return route.fulfill({status:204,headers});
    requests.push(url.pathname);
    assert.equal(route.request().headers().authorization,undefined,'synthetic public fixture must not send credentials');
    const reply=(status,body)=>route.fulfill({status,json:body,headers});
    if(url.pathname===mockRepo)return reply(200,{default_branch:'wrong-ref',private:false});
    if(url.pathname===`${mockRepo}/git/trees/${exactRef}`)return reply(200,{tree});
    if(url.pathname.startsWith(`${mockRepo}/git/blobs/`)){const bytes=blobs.get(url.pathname.split('/').at(-1));if(bytes)return reply(200,{encoding:'base64',content:bytes.toString('base64')});}
    if(url.pathname==='/search/repositories')return reply(200,{items:[],total_count:0});
    return reply(404,{message:'Not found'});
  });
  await context.route('https://raw.githubusercontent.com/arashashrafii/asan-starter-theme/main/assets/**', async route=>{
    const name=new URL(route.request().url()).pathname.split('/').at(-1);
    if(!['studio.json','studio.fa.json'].includes(name))return route.fulfill({status:404});
    return route.fulfill({status:200,body:await readFile(path.join(starterRoot,name)),headers:{'access-control-allow-origin':'*','content-type':'application/json'}});
  });
  const apiDiagnostics={failed:0,networkErrors:[],status:{}};
  const completedResponses=[];
  const page=await context.newPage();page.setDefaultTimeout(60_000);
  page.on('requestfailed',r=>{if(r.url().startsWith('https://api.github.com/')){apiDiagnostics.failed++;apiDiagnostics.networkErrors.push(r.failure()?.errorText);}});
  page.on('response',r=>{
    if(!r.url().startsWith('https://api.github.com/'))return;
    apiDiagnostics.status[r.status()]=(apiDiagnostics.status[r.status()]||0)+1;
    const pathname=new URL(r.url()).pathname,status=r.status();
    void r.finished().then(
      error=>completedResponses.push({pathname,status,complete:!error}),
      ()=>completedResponses.push({pathname,status,complete:false})
    );
  });
  function completedSnapshot(before) {
    const fresh=completedResponses.slice(before);
    const expectedBlobs=tree.map(entry=>`${mockRepo}/git/blobs/${entry.sha}`).sort();
    const actualBlobs=fresh.filter(r=>r.pathname.startsWith(`${mockRepo}/git/blobs/`)).map(r=>r.pathname).sort();
    const actualTrees=fresh.filter(r=>r.pathname.startsWith(`${mockRepo}/git/trees/`)).map(r=>r.pathname);
    const allSucceeded=fresh.every(r=>r.status===200&&r.complete);
    return {fresh,expectedBlobs,actualBlobs,actualTrees,allSucceeded,
      complete:allSucceeded&&actualBlobs.length===expectedBlobs.length&&
        actualBlobs.every((path,i)=>path===expectedBlobs[i])&&
        actualTrees.length===1&&actualTrees[0]===`${mockRepo}/git/trees/${exactRef}`};
  }
  async function assertCompletedSnapshot(before) {
    const deadline=Date.now()+15000;
    let snapshot;
    do {
      snapshot=completedSnapshot(before);
      if(snapshot.complete)break;
      await page.waitForTimeout(100);
    }while(Date.now()<deadline);
    assert.ok(snapshot.allSucceeded,'every operation API response must finish with HTTP200');
    assert.deepEqual(snapshot.actualTrees,[`${mockRepo}/git/trees/${exactRef}`]);
    assert.deepEqual(snapshot.actualBlobs,snapshot.expectedBlobs,'each exact expected blob SHA must complete with HTTP200');
  }
  const enableSemantics=async()=>{const placeholder=page.locator('flt-semantics-placeholder');await placeholder.waitFor({state:'attached'});await placeholder.evaluate(node=>node.click());};
  await page.goto(`http://127.0.0.1:${server.address().port}/`);await enableSemantics();
  await page.getByRole('button',{name:'Start with Theme'}).waitFor({state:'attached'});
  await page.getByRole('img',{name:/AsanStarter/i}).first().click();await page.getByRole('button',{name:'Start with Theme'}).click();
  await page.getByText('Settings',{exact:true}).first().click();
  const alertClose=()=>page.getByRole('button',{name:'Close',exact:true}).first();
  async function dismissAlert() {
    const close=alertClose();
    if(await close.count()&&await close.isVisible()) {
      await close.click();
      await close.waitFor({state:'hidden',timeout:10000});
    }
  }
  async function assertFreshAlertTone(tone) {
    // Flutter renders the alert text on CanvasKit; in Web it is not a
    // dependable DOM text selector even when visually present. The widget
    // semantics regression separately verifies exact announced text.
    // Here a newly visible dismissable banner and its actual rendered
    // danger/info tone distinguish failure from success, in addition to the
    // exact completed requests and durable before/after state below.
    const close=alertClose();
    await close.waitFor({state:'visible',timeout:20000});
    const box=await close.boundingBox();
    assert.ok(box,'fresh visible alert must have bounds');
    const screenshot=await page.screenshot();
    const colors=await page.evaluate(async({png,box})=>{
      const bytes=Uint8Array.from(atob(png),c=>c.charCodeAt(0));
      const bitmap=await createImageBitmap(new Blob([bytes],{type:'image/png'}));
      try {
        const canvas=document.createElement('canvas');canvas.width=bitmap.width;canvas.height=bitmap.height;
        const ctx=canvas.getContext('2d');ctx.drawImage(bitmap,0,0);
        const sx=bitmap.width/window.innerWidth,sy=bitmap.height/window.innerHeight;
        return [40,65,90].map(dx=>Array.from(ctx.getImageData(Math.round((box.x-dx)*sx),Math.round((box.y+box.height/2)*sy),1,1).data).slice(0,3));
      } finally {bitmap.close();}
    },{png:screenshot.toString('base64'),box});
    const matches=colors.filter(([r,g,b])=>tone==='danger'?(r-g>=6&&r-b>=6):(b-r>=6&&b-g>=3));
    assert.ok(matches.length>=2,`fresh visible alert must have the expected ${tone} tone`);
  }
  async function waitForDurableSiteName(expected,timeoutMs=120000) {
    const deadline=Date.now()+timeoutMs;
    do {
      const state=await readOfflineContent(page);
      if(state?.site?.name===expected)return;
      await page.waitForTimeout(500);
    } while(Date.now()<deadline);
    assert.fail('Actual repository site did not commit the expected durable content');
  }
  await dismissAlert();
  await page.getByRole('button',{name:'Import Theme (ZIP / GitHub)'}).click();
  const repositoryLabel='GitHub Repository (owner/repo or URL)', branchLabel='Branch (optional)';
  const repoValue='test-owner/synthetic-large-theme';
  async function typeFlutterField(label,value) {
    const field=page.getByRole('textbox',{name:label});
    await field.click();
    await page.keyboard.press('Control+A');
    await page.keyboard.type(value,{delay:15});
    await page.waitForFunction(v=>Array.from(document.querySelectorAll('input,textarea,[contenteditable=true]')).some(n=>(n.value??n.textContent)===v),value,{timeout:10000});
    await page.keyboard.press('Tab');
    console.log('Keyboard field entered and blurred');
  }
  await typeFlutterField(repositoryLabel,repoValue);
  await typeFlutterField(branchLabel,exactRef);
  // Refocus fields to confirm real editor input survived blur/focus.
  for(const [label,value] of [[repositoryLabel,repoValue],[branchLabel,exactRef]]) {
    await page.getByRole('textbox',{name:label}).click();
    await page.waitForFunction(v=>document.activeElement?.value===v || Array.from(document.querySelectorAll('input,textarea,[contenteditable=true]')).some(n=>(n.value??n.textContent)===v),value,{timeout:10000});
    await page.keyboard.press('Tab');
  }
  console.log('Repository and ref keyboard values retained');
  const fullSiteLabel='Import repository site content too (replace current site)';
  const fullSite=page.getByRole('checkbox',{name:fullSiteLabel});
  await fullSite.click();
  // Flutter updates aria-checked on the next rendered semantics frame.
  // Wait for the actual state instead of Playwright's immediate DOM check.
  await page.waitForFunction(label=>Array.from(document.querySelectorAll('[role="checkbox"]')).some(node=>node.getAttribute('aria-label')===label&&node.getAttribute('aria-checked')==='true'),fullSiteLabel,{timeout:10000});
  assert.equal(await fullSite.getAttribute('aria-checked'),'true');
  const initialResponseStart=completedResponses.length;
  await page.getByRole('button',{name:'Import from GitHub'}).click();
  await page.getByRole('button',{name:'Import Theme + Demo Content'}).click();
  try {
    await waitForDurableSiteName(fixture.native.site.name);
    await assertCompletedSnapshot(initialResponseStart);
    await assertFreshAlertTone('info');
  } catch(error) {
    console.log('Synthetic API diagnostics',JSON.stringify({requestCount:requests.length,...apiDiagnostics}));
    throw error;
  }
  const saved=await readOfflineContent(page);
  assert.equal(saved.site.name,fixture.native.site.name);assert.equal(saved.site.links[0].url,fixture.native.site.links[0].url);
  assert.equal(saved.pages.length,2);assert.equal(saved.collections.length,1);assert.equal(saved.items.length,20);
  assert.ok(requests.includes(`${mockRepo}/git/trees/${exactRef}`));assert.ok(!requests.some(p=>p.endsWith('/wrong-ref')));
  assert.equal(requests.filter(p=>p.startsWith(`${mockRepo}/git/blobs/`)).length,tree.length);
  const bundle=await readOfflineString(page,'theme-bundle-v1-corporate');assert.ok(bundle.length>5*1024*1024);
  const media=JSON.parse(await readOfflineString(page,'studio-offline-media-v1'));assert.equal(Object.keys(media).length,236);
  for(const [src,url] of Object.entries(media))assert.equal(sha256(Buffer.from(url.split(',')[1],'base64')),sha256(fixture.files.get(src.slice(1))));
  await page.reload();await enableSemantics();
  await page.getByText('Settings',{exact:true}).first().click();
  assert.deepEqual(await readOfflineContent(page),saved);
  assert.equal(await readOfflineString(page,'theme-bundle-v1-corporate'),bundle);
  // Settings refresh is a full validated transaction, including static assets.
  // First corrupt the refreshed static logo: existing content and ZIP must remain.
  const samplePath='data/fixture.json', logoPath='static/images/fixture-logo.png';
  const refresh={...fixture.native,site:{...fixture.native.site,name:'Refreshed synthetic site'}};
  updateFile(samplePath,Buffer.from(JSON.stringify(refresh)));
  updateFile(logoPath,Buffer.from([137,80,78,71,13,10,26,10]));
  async function importSettings(tone) {
    await dismissAlert();
    const before=requests.length;
    const beforeResponses=completedResponses.length;
    const failedBefore=apiDiagnostics.failed;
    const buttons=page.getByRole('button',{name:'Import Theme Example Data',exact:true});
    await buttons.first().click();
    await buttons.last().click();
    const deadline=Date.now()+120000;
    let completed=false;
    do {
      const fresh=requests.slice(before);
      if(fresh.filter(p=>p.startsWith(`${mockRepo}/git/blobs/`)).length===tree.length &&
          fresh.includes(`${mockRepo}/git/trees/${exactRef}`) &&
          completedSnapshot(beforeResponses).complete &&
          await buttons.first().isEnabled() &&
          await alertClose().count() && await alertClose().isVisible()) {
        completed=true;
        break;
      }
      await page.waitForTimeout(500);
    } while(Date.now()<deadline);
    assert.ok(completed,'Settings refresh must finish the actual exact-ref request set and show a new alert');
    const fresh=requests.slice(before);
    assert.equal(fresh.filter(p=>p.startsWith(`${mockRepo}/git/blobs/`)).length,tree.length);
    assert.ok(fresh.includes(`${mockRepo}/git/trees/${exactRef}`));
    assert.ok(!fresh.some(p=>p.endsWith('/wrong-ref')));
    assert.equal(apiDiagnostics.failed,failedBefore);
    await assertCompletedSnapshot(beforeResponses);
    await assertFreshAlertTone(tone);
  }
  await importSettings('danger');
  assert.deepEqual(await readOfflineContent(page),saved);
  assert.equal(await readOfflineString(page,'theme-bundle-v1-corporate'),bundle);
  updateFile(logoPath,null);
  await importSettings('danger');
  assert.deepEqual(await readOfflineContent(page),saved);
  assert.equal(await readOfflineString(page,'theme-bundle-v1-corporate'),bundle);
  // A valid refreshed snapshot must persist the replacement static asset.
  const newLogo=png(301);updateFile(logoPath,newLogo);
  await importSettings('info');
  assert.equal((await readOfflineContent(page)).site.name,refresh.site.name);
  const refreshedBundle=await readOfflineString(page,'theme-bundle-v1-corporate');
  assert.equal(sha256(readZip(Buffer.from(refreshedBundle,'base64')).get(logoPath)),sha256(newLogo));
  await page.reload();await enableSemantics();
  await page.getByText('Settings',{exact:true}).first().click();
  assert.equal(await readOfflineString(page,'theme-bundle-v1-corporate'),refreshedBundle);
  assert.equal((await readOfflineContent(page)).site.name,refresh.site.name);

  await dismissAlert();
  // Flutter's semantics textbox may accept fill without delivering the retained
  // value to the actual editor. Use the same real keyboard path as repo input.
  await typeFlutterField('Site Name','Edited synthetic site');
  // The helper verifies the actual editable value; also verify the debounced
  // draft before Save, rather than treating a semantics-wrapper fill as an edit.
  const draftDeadline=Date.now()+10000;
  let editedDraftName=null;
  do {
    const draft=await readOfflineString(page,'studio-draft-v2');
    editedDraftName=draft===null?null:JSON.parse(draft).site?.name;
    if(editedDraftName==='Edited synthetic site')break;
    await page.waitForTimeout(100);
  }while(Date.now()<draftDeadline);
  assert.equal(editedDraftName,'Edited synthetic site','Keyboard edit must persist the exact draft before Save');
  await page.getByRole('button',{name:'Save Changes',exact:true}).click();
  await waitForDurableSiteName('Edited synthetic site');
  await assertFreshAlertTone('info');
  await page.reload();await enableSemantics();await page.getByRole('button',{name:'Open live site preview',exact:true}).first().waitFor();
  assert.equal((await readOfflineContent(page)).site.name,'Edited synthetic site');
  await page.getByRole('button',{name:'Open live site preview',exact:true}).first().click();
  const build=page.getByRole('button',{name:'Build Hugo Preview'});if(await build.count())await build.click();
  const frame=page.frameLocator('iframe[title="Hugo Preview"]');await frame.getByText('Edited synthetic site',{exact:true}).waitFor({timeout:90_000});
  await context.setOffline(true);
  const downloaded=page.waitForEvent('download',{timeout:120_000});await page.getByRole('button',{name:'Export Static ZIP',exact:true}).click();
  const zip=readZip(await readFile(await (await downloaded).path()));
  assert.match(zip.get('index.html').toString('utf8'),/Edited synthetic site/);
  assert.match(zip.get('index.html').toString('utf8'),/https:\/\/example.test\/contact/);
  assert.equal(sha256(zip.get('images/fixture-logo.png')),sha256(newLogo));
  for(const [name,bytes] of fixture.files)if(name.startsWith('media/'))assert.equal(sha256(zip.get(name)),sha256(bytes));
});
