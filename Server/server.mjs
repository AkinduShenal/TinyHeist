import http from 'node:http';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { spawn } from 'node:child_process';
import readline from 'node:readline';
import { WebSocketServer, WebSocket } from 'ws';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const revision = 'tinyheist-five-maps-1';
const version = 1;
const catalog = JSON.parse(fs.readFileSync(path.join(root, 'GameData/campaign.json')));
const maps = new Set(catalog.map(e => e.missionId));
const binaries = ['.build/release/TinyHeistRoomHost', '.build/out/Products/Release/TinyHeistRoomHost', '.build/debug/TinyHeistRoomHost', '.build/out/Products/Debug/TinyHeistRoomHost'].map(p => path.join(root, p));
const binary = process.env.AUTHORITY_BIN || binaries.find(p => fs.existsSync(p));
if (!binary) throw new Error('Build TinyHeistRoomHost with Swift before starting the server.');
const authority = spawn(binary, [path.join(root, 'GameData')], { stdio: ['pipe', 'pipe', 'pipe'] });
const rooms = new Map();
const guesses = new Map();
let stopping = false;
let authorityReady = false;
const roomLimit = Math.max(1, Math.min(20, Number(process.env.ROOM_LIMIT) || 8));
const server = http.createServer((req, res) => {
  res.writeHead(req.url === '/health' ? (authorityReady && !stopping ? 200 : 503) : 404, { 'content-type': 'application/json' });
  res.end(JSON.stringify(req.url === '/health' ? { ok: authorityReady && !stopping, protocol: version, revision, rooms: rooms.size } : { error: 'Not found' }));
});
const sockets = new WebSocketServer({ noServer: true, maxPayload: 8192, perMessageDeflate: false, clientTracking: true });
server.on('upgrade', (req, socket, head) => {
  if (req.url !== '/rooms' || stopping || sockets.clients.size >= 64) { socket.destroy(); return; }
  sockets.handleUpgrade(req, socket, head, ws => sockets.emit('connection', ws, req));
});
function send(ws, data) {
  if (ws?.readyState !== WebSocket.OPEN) return;
  if (ws.bufferedAmount > 262144) { ws.terminate(); return; }
  ws.send(JSON.stringify({ v: version, revision, ...data }));
}
function dto(room) {
  return { code: room.code, hostID: room.hostID, mapID: room.mapID, phase: room.phase === 'starting' ? 'countdown' : room.phase,
    countdown: room.countdown ?? null, members: [...room.members.values()].map(m => ({ id: m.id, name: m.name, operative: m.operative, ready: m.ready, connected: !!m.ws })) };
}
function broadcast(room, message) { for (const member of room.members.values()) send(member.ws, message); }
function publish(room) { broadcast(room, { type: 'room', room: dto(room) }); }
function command(data) {
  if (!authority.stdin.writable || authority.stdin.writableLength > 131072) { shutdown('Server busy. Please reconnect later.'); return; }
  authority.stdin.write(JSON.stringify(data) + '\n');
}
function closeRoom(room, reason) {
  if (!rooms.has(room.code)) return;
  rooms.delete(room.code); command({ op: 'close', room: room.code });
  for (const member of room.members.values()) {
    clearTimeout(member.disconnectTimer); send(member.ws, { type: 'ended', message: reason });
    if (member.ws) { member.ws.room = null; member.ws.member = null; member.ws.close(1000, 'Room ended'); }
  }
}
function drop(room, member) {
  clearTimeout(member.disconnectTimer);
  if (member.id === room.hostID) { closeRoom(room, 'The host left the room.'); return; }
  room.members.delete(member.id); command({ op: 'remove', room: room.code, playerID: member.id }); publish(room);
}
function code() {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ2346789';
  let value;
  do { value = Array.from({ length: 6 }, () => alphabet[crypto.randomInt(alphabet.length)]).join(''); } while (rooms.has(value));
  return value;
}
function neutral() { return { direction: { x: 0, y: 0 }, interact: false, sneak: false, dash: false, ability: false, takedown: false, passage: false }; }
function assign(ws, room, message) {
  const name = Array.from(String(message.name || '').normalize('NFKC').replace(/\p{C}/gu, '').trim()).slice(0, 16).join('');
  if (!name || !['shade', 'echo', 'runner'].includes(message.operative)) throw new Error('Choose a name and operative.');
  const member = { id: crypto.randomUUID(), token: crypto.randomBytes(24).toString('base64url'), name, operative: message.operative, ready: false, ws,
    lastSeq: -1, lastInput: 0, input: neutral(), pending: {}, puzzles: [] };
  room.members.set(member.id, member); ws.room = room; ws.member = member;
  if (!room.hostID) { room.hostID = member.id; member.ready = true; }
  send(ws, { type: 'welcome', playerID: member.id, token: member.token, seq: member.lastSeq, room: dto(room) }); publish(room);
}
function bounded(value) { return typeof value === 'number' && Number.isFinite(value) ? Math.max(-1, Math.min(1, value)) : 0; }
sockets.on('connection', (ws, req) => {
  ws.alive = true; ws.rateStart = Date.now(); ws.rate = 0;
  const idle = setTimeout(() => { if (!ws.member) ws.close(1008, 'Join a room first'); }, 90000);
  ws.on('pong', () => { ws.alive = true; });
  ws.on('error', () => {});
  ws.on('message', raw => {
    try {
      if (Date.now() - ws.rateStart >= 1000) { ws.rateStart = Date.now(); ws.rate = 0; }
      if (++ws.rate > 60) { ws.close(1008, 'Too many requests'); return; }
      const message = JSON.parse(raw.toString());
      if (!message || message.v !== version || message.revision !== revision) { send(ws, { type: 'error', message: 'Update Tiny Heist to connect to this server.' }); ws.close(1008); return; }
      if (message.type === 'resume') {
        if (ws.member) throw new Error('Already in a room.');
        const room = rooms.get(String(message.roomCode || '').toUpperCase());
        const member = room && [...room.members.values()].find(m => typeof message.token === 'string' && m.token === message.token);
        if (!member || member.ws) throw new Error('The reconnect window expired. Join a new room.');
        clearTimeout(member.disconnectTimer); member.ws = ws; member.input = neutral(); member.pending = {}; member.puzzles = [];
        ws.room = room; ws.member = member; room.activity = Date.now();
        send(ws, { type: 'welcome', playerID: member.id, token: member.token, seq: member.lastSeq, room: dto(room), snapshot: room.snapshot }); publish(room); return;
      }
      if (message.type === 'create' || message.type === 'join') {
        if (!authorityReady) throw new Error('The room server is starting. Please try again shortly.');
        if (ws.member) throw new Error('Leave the current room first.');
        const address = req.socket.remoteAddress || 'unknown';
        let rate = guesses.get(address);
        if (!rate || Date.now() - rate.since > 60000) { rate = { since: Date.now(), count: 0 }; guesses.set(address, rate); }
        if (++rate.count > 20) throw new Error('Too many room attempts. Try again in a minute.');
        if (message.type === 'create') {
          if (rooms.size >= roomLimit) throw new Error('All rooms are busy. Try again shortly.');
          const room = { code: code(), hostID: '', mapID: 'gallery_01', phase: 'lobby', members: new Map(), activity: Date.now() };
          // Validate the member before committing a room, avoiding empty-room leaks.
          assign(ws, room, message); rooms.set(room.code, room); return;
        }
        const room = rooms.get(String(message.roomCode || '').toUpperCase());
        if (!room) throw new Error('Room not found. Check the six-character code.');
        if (room.phase !== 'lobby') throw new Error('This mission has already started.');
        if (room.members.size >= 4) throw new Error('This room is full.');
        room.activity = Date.now(); assign(ws, room, message); return;
      }
      const { room, member } = ws;
      if (!room || !member || !rooms.has(room.code)) throw new Error('Create or join a room first.');
      room.activity = Date.now();
      switch (message.type) {
        case 'ready':
          if (room.phase !== 'lobby') throw new Error('The mission is already starting.');
          member.ready = message.ready === true; publish(room); break;
        case 'map':
          if (room.hostID !== member.id || room.phase !== 'lobby' || !maps.has(message.mapID)) throw new Error('Only the host can choose a map before the mission.');
          room.mapID = message.mapID;
          for (const m of room.members.values()) m.ready = m.id === room.hostID;
          publish(room); break;
        case 'start':
          if (room.hostID !== member.id || room.phase !== 'lobby' || room.members.size < 2 || [...room.members.values()].some(m => !m.ready || !m.ws)) throw new Error('At least two connected players must be ready.');
          room.phase = 'countdown'; room.countdown = 3; room.deadline = Date.now() + 3000; publish(room); break;
        case 'input': {
          if (room.phase !== 'playing' || !Number.isSafeInteger(message.seq) || message.seq <= member.lastSeq) return;
          member.lastSeq = message.seq; member.lastInput = Date.now();
          const input = message.input || {};
          member.input = { ...neutral(), direction: { x: bounded(input.direction?.x), y: bounded(input.direction?.y) }, interact: input.interact === true, sneak: input.sneak === true };
          for (const key of ['dash', 'ability', 'takedown', 'passage']) member.pending[key] ||= input[key] === true;
          if (input.puzzle && typeof input.puzzle.id === 'string' && input.puzzle.id.length <= 80 && Number.isInteger(input.puzzle.choice) && input.puzzle.choice >= 0 && input.puzzle.choice <= 3 && member.puzzles.length < 4) member.puzzles.push({ id: input.puzzle.id, choice: input.puzzle.choice });
          break;
        }
        case 'rematch':
          if (room.hostID !== member.id || room.phase !== 'finished') throw new Error('Only the host can return the team to the lobby.');
          room.phase = 'lobby'; room.snapshot = undefined;
          for (const m of room.members.values()) { m.ready = m.id === room.hostID; m.input = neutral(); m.pending = {}; m.puzzles = []; }
          command({ op: 'close', room: room.code }); publish(room); break;
        case 'leave':
          ws.room = null; ws.member = null; member.ws = null; drop(room, member); send(ws, { type: 'left' }); ws.close(1000, 'Left room'); break;
        default: throw new Error('Unsupported room request.');
      }
    } catch (error) { send(ws, { type: 'error', message: error instanceof SyntaxError ? 'Invalid room message.' : error.message }); }
  });
  ws.on('close', () => {
    clearTimeout(idle);
    const { room, member } = ws;
    if (!room || !member || !rooms.has(room.code) || member.ws !== ws) return;
    member.ws = null; member.input = neutral(); member.pending = {}; member.puzzles = [];
    publish(room);
    member.disconnectTimer = setTimeout(() => { if (rooms.has(room.code) && !member.ws) drop(room, member); }, 10000);
  });
});
readline.createInterface({ input: authority.stdout }).on('line', line => {
  try {
    const message = JSON.parse(line);
    if (message.ready === true) { authorityReady = true; return; }
    const room = rooms.get(message.room);
    if (!room) return;
    if (message.error) { closeRoom(room, 'The mission could not be started. Please create another room.'); return; }
    if (!message.snapshot) return;
    room.snapshot = message.snapshot;
    if (room.phase === 'starting') { room.phase = 'playing'; publish(room); }
    if (message.snapshot.world.outcome !== 'playing' && room.phase !== 'finished') { room.phase = 'finished'; publish(room); }
    broadcast(room, { type: 'snapshot', snapshot: message.snapshot });
  } catch { shutdown('The game authority stopped. Please reconnect later.'); }
});
authority.stderr.on('data', () => {});
authority.on('error', () => shutdown('The game authority is unavailable.'));
authority.on('exit', () => { if (!stopping) shutdown('The game authority stopped.'); });
function stepRooms() {
  for (const room of rooms.values()) {
    if (['lobby', 'finished'].includes(room.phase) && Date.now() - room.activity > 600000) { closeRoom(room, 'The idle room expired.'); continue; }
    if (room.phase === 'countdown') {
      if (room.members.size < 2 || [...room.members.values()].some(m => !m.ready || !m.ws)) {
        room.phase = 'lobby'; room.countdown = null; publish(room); continue;
      }
      const seconds = Math.max(0, Math.ceil((room.deadline - Date.now()) / 1000));
      if (seconds !== room.countdown) { room.countdown = seconds; publish(room); }
      if (seconds === 0) { room.phase = 'starting'; command({ op: 'start', room: room.code, mapID: room.mapID, members: dto(room).members }); }
    }
    if (room.phase !== 'playing') continue;
    const inputs = {};
    for (const m of room.members.values()) {
      const fresh = m.ws && Date.now() - m.lastInput < 500;
      inputs[m.id] = fresh ? { ...m.input, ...m.pending, puzzle: m.puzzles.shift() } : neutral();
      m.pending = {};
    }
    command({ op: 'tick', room: room.code, inputs });
  }
}
let lastTime = performance.now(), accumulator = 0;
const clock = setInterval(() => {
  const now = performance.now(); accumulator += Math.min(250, now - lastTime); lastTime = now;
  let count = 0;
  while (accumulator >= 1000 / 30 && count++ < 8) { stepRooms(); accumulator -= 1000 / 30; }
}, 1000 / 60);
const heartbeat = setInterval(() => {
  for (const ws of sockets.clients) { if (!ws.alive) { ws.terminate(); continue; } ws.alive = false; ws.ping(); }
  for (const [key, rate] of guesses) if (Date.now() - rate.since > 60000) guesses.delete(key);
}, 5000);
function shutdown(reason) {
  if (stopping) return; stopping = true;
  clearInterval(clock); clearInterval(heartbeat);
  for (const room of [...rooms.values()]) closeRoom(room, reason);
  for (const ws of sockets.clients) ws.close(1001, 'Server stopping');
  authority.stdin.end(); authority.kill('SIGTERM');
  server.close(() => process.exit(0));
  setTimeout(() => process.exit(0), 1500).unref();
}
process.on('SIGTERM', () => shutdown('The server is restarting. Create a new room shortly.'));
process.on('SIGINT', () => shutdown('The server was stopped.'));
server.listen(Number(process.env.PORT) || 8787, process.env.HOST || '127.0.0.1', () => console.log('Tiny Heist private-room server ready.'));
