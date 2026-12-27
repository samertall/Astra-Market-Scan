import test from 'node:test';import assert from 'node:assert/strict';import {cleanReport,isPhoto,photoPrompt} from '../lib/core.js';import {stripeEnabled,stripeFulfillment} from '../lib/stripe.js';
test('valid image and prompt',()=>{assert.equal(isPhoto('data:image/jpeg;base64,AAAA'),true);assert.equal(isPhoto('https://example.com/photo'),false);assert.match(photoPrompt('group'),/never|Never/);});
test('bounds, invalid range, and confidence',()=>{const r=cleanReport({summary:'Finds',picks:[{label:'Camera',reason:'Looks like a camera',min:99,max:120,box:[95,10,25,50],confidence:'Medium'},{label:'Watch',reason:'unclear',min:100,max:20,confidence:'certain'}]},'group');assert.deepEqual(r.picks[0].box,[95,10,5,50]);assert.equal(r.picks[1].min,null);assert.equal(r.picks[1].confidence,'Low');assert.equal(cleanReport({summary:'Finds',picks:r.picks},'single').picks.length,1);});
test('empty photos can return no finds',()=>assert.deepEqual(cleanReport({summary:'Nothing identifiable',picks:[]},'group').picks,[]));
test('payments fail closed',()=>{assert.equal(stripeEnabled({}),false);assert.equal(stripeFulfillment({},{}),null)});

