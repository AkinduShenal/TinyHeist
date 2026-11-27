import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { WebSocket } from 'ws';

const port = Number(process.env.TEST_PORT) || 18787;
const address = `ws://127.0.0.1:${port}/rooms`;
const revision = 'tinyheist-five-maps-1';
const peers = new Set();
let service;
const sleep = ms => new Promise(resolve => setTimeout(resolve, ms));
class Peer {
  constructor(socket) {
    this.socket = socket; this.messages = []; this.seq = 0;
    socket.on('message', raw => this.messages.push(JSON.parse(raw.toString())));
    peers.add(this);
  }
  static async open() {
    const socket = new WebSocket(address); const peer = new Peer(socket);
    await new Promise((resolve, reject) => { socket.once('open', resolve); socket.once('error', reject); });
    return peer;
  }
  send(type, values = {}) { this.socket.send(JSON.stringify({ v: 1, revision, type, ...values })); }
  async wait(type, predicate = () => true, timeout = 6000) {
    const start = Date.now();
    while (Date.now() - start < timeout) {
      const index = this.messages.findIndex(m => m.type === type && predicate(m));
      if (index >= 0) return this.messages.splice(index, 1)[0];
      await sleep(15);
    }
    throw new Error(`Timed out waiting for ${type}`);
  }
  input(values = {}) {
    this.send('input', { seq: ++this.seq, input: { direction: { x: 0, y: 0 }, interact: false, sneak: false, dash: false, ability: false, takedown: false, passage: false, ...values } });
  }
  close() { if (this.socket.readyState === WebSocket.OPEN) this.socket.close(); peers.delete(this); }
}
async function create(name = 'Host') {
  const peer = await Peer.open(); peer.send('create', { name, operative: 'shade' });
  const welcome = await peer.wait('welcome'); peer.id = welcome.playerID; peer.code = welcome.room.code; peer.token = welcome.token; return peer;
}
async function join(host, name = 'Guest') {
  const peer = await Peer.open(); peer.send('join', { roomCode: host.code, name, operative: 'runner' });
  const welcome = await peer.wait('welcome'); peer.id = welcome.playerID; peer.code = host.code; peer.token = welcome.token; return peer;
}
async function leave(host, guests = []) {
  host.send('leave'); await host.wait('left');
  for (const guest of guests) { await guest.wait('ended'); guest.close(); }
  host.close();
}
before(async () => {
  if (process.env.TEST_EXTERNAL_SERVICE !== '1') service = spawn(process.execPath, ['server.mjs'], { env: { ...process.env, PORT: String(port), HOST: '127.0.0.1' }, stdio: ['ignore','pipe','pipe'] });
  for (let count = 0; count < 200; count++) {
    try { if ((await fetch(`http://127.0.0.1:${port}/health`)).ok) return; } catch {}
    if (service && service.exitCode !== null) throw new Error('Room server exited before becoming healthy.');
    await sleep(50);
  }
  throw new Error('Room server did not become healthy.');
});
after(async () => { for (const p of peers) p.close(); service?.kill('SIGTERM'); await sleep(200); });

test('version mismatch and unknown room codes fail explicitly', async () => {
  const bad = await Peer.open(); bad.send('create', { revision: 'old', name: 'Old', operative: 'shade' });
  assert.match((await bad.wait('error')).message, /Update/); bad.close();
  const missing = await Peer.open(); missing.send('join', { roomCode: 'AAAAAA', name: 'Guest', operative: 'shade' });
  assert.match((await missing.wait('error')).message, /not found/); missing.close();
});

test('host map choice resets ready state; only ready teams can start', async () => {
  const host = await create(); host.send('start'); assert.match((await host.wait('error')).message, /two/);
  const guest = await join(host); guest.send('map', { mapID: 'lunar_05' }); assert.match((await guest.wait('error')).message, /Only the host/);
  guest.send('ready', { ready: true }); await host.wait('room', m => m.room.members.length === 2 && m.room.members.every(p => p.ready));
  host.send('map', { mapID: 'clockwork_03' });
  const changed = await guest.wait('room', m => m.room.mapID === 'clockwork_03');
  assert.equal(changed.room.members.find(p => p.id === guest.id).ready, false);
  host.send('start'); assert.match((await host.wait('error')).message, /ready/);
  guest.send('ready', { ready: true }); await host.wait('room', m => m.room.mapID === 'clockwork_03' && m.room.members.every(p => p.ready));
  host.send('start'); const active = await host.wait('room', m => m.room.phase === 'playing');
  assert.equal(active.room.mapID, 'clockwork_03');
  const snapshot = await guest.wait('snapshot'); assert.equal(snapshot.snapshot.players.length, 2); assert.equal(snapshot.snapshot.world.remainingTicks, 5400);
  await leave(host, [guest]);
});

test('private rooms cap at four and an explicit guest leave frees its slot', async () => {
  const host = await create(); const guests = [await join(host,'One'),await join(host,'Two'),await join(host,'Three')];
  const fifth = await Peer.open(); fifth.send('join', { roomCode: host.code, name: 'Fifth', operative: 'shade' });
  assert.match((await fifth.wait('error')).message, /full/); fifth.close();
  guests[2].send('leave'); await guests[2].wait('left'); guests[2].close();
  const roster = await host.wait('room', m => m.room.members.length === 3); assert.equal(roster.room.members.length,3);
  await leave(host, guests.slice(0,2));
});

test('a departing guest cancels the countdown instead of starting a one-player room', async () => {
  const host = await create(); const guest = await join(host);
  guest.send('ready', { ready: true });
  await host.wait('room', m => m.room.members.length === 2 && m.room.members.every(p => p.ready));
  host.send('start'); await host.wait('room', m => m.room.phase === 'countdown');
  guest.send('leave'); await guest.wait('left'); guest.close();
  await host.wait('room', m => m.room.phase === 'lobby' && m.room.members.length === 1);
  host.send('start'); assert.match((await host.wait('error')).message, /two/);
  await leave(host);
});

test('real input moves the server actor, shares loot, rejects forged state and resumes a guest', async () => {
  const host = await create(); const guest = await join(host);
  guest.send('ready', { ready: true }); await host.wait('room', m => m.room.members.length === 2 && m.room.members.every(p => p.ready));
  host.send('start'); await host.wait('snapshot');
  const movement = setInterval(() => host.input({ direction: { x: 1, y: 0 }, sneak: true }), 33);
  let arrival;
  try { arrival = await host.wait('snapshot', m => m.snapshot.players.find(p => p.id === host.id).state.player.x >= 4.4); }
  finally { clearInterval(movement); host.input(); }
  const x = arrival.snapshot.players.find(p => p.id === host.id).state.player.x;
  assert.ok(x < 4.7);
  const interaction = setInterval(() => host.input({ interact: true }), 33);
  try { await guest.wait('snapshot', m => m.snapshot.world.score === 100); }
  finally { clearInterval(interaction); host.input(); }
  host.send('snapshot', { score: 999999 }); assert.match((await host.wait('error')).message, /Unsupported/);
  host.send('input', { seq: ++host.seq, input: { direction: { x: 0,y: 0 }, interact: false, sneak: false }, score: 999999, position: { x: 22,y: 15 } });
  const proof = await guest.wait('snapshot', m => m.snapshot.world.tick > arrival.snapshot.world.tick + 15);
  assert.equal(proof.snapshot.world.score,100); assert.ok(proof.snapshot.players.find(p => p.id === host.id).state.player.x < 4.8);
  const oldTick = proof.snapshot.world.tick;
  guest.socket.terminate(); peers.delete(guest);
  await host.wait('room', m => m.room.members.some(p => p.id === guest.id && !p.connected));
  const resumed = await Peer.open(); resumed.send('resume', { roomCode: host.code, token: guest.token });
  const welcome = await resumed.wait('welcome'); resumed.id = welcome.playerID;
  assert.equal(welcome.playerID,guest.id); assert.ok(welcome.snapshot.world.tick >= oldTick);
  await leave(host,[resumed]);
});
