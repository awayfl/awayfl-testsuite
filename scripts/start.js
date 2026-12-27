#!/usr/bin/env node
// yarn start: watch-build the TestPlayer (bin/) and the Author UI (ui/dist-author/) with Vite,
// then run the viewer on port 8080.
const { spawn } = require('child_process');
const fs = require('fs');
const path = require('path');

const root = path.join(__dirname, '..');
const vite = path.join(root, 'node_modules', 'vite', 'bin', 'vite.js');
const children = [];
let stopping = false;

function stop(code) {
	if (stopping) return;
	stopping = true;
	for (const c of children) c.kill('SIGTERM');
	process.exit(code);
}

function run(args) {
	const child = spawn(process.execPath, args, { cwd: root, stdio: 'inherit' });
	children.push(child);
	child.on('exit', (code) => stop(code || 0));
	return child;
}

process.on('SIGINT', () => stop(0));
process.on('SIGTERM', () => stop(0));

// start from a clean dev build, like prebuild:dev
fs.rmSync(path.join(root, 'bin'), { recursive: true, force: true });

run([vite, 'build', '--config', 'vite.config.player.ts', '--mode', 'development', '--watch']);
run([vite, 'build', '--config', 'ui/vite.config.author.ts', '--watch']);

const playerReady = path.join(root, 'bin', 'index.html');
const authorReady = path.join(root, 'ui', 'dist-author', 'index.html');
const timer = setInterval(() => {
	if (fs.existsSync(playerReady) && fs.existsSync(authorReady)) {
		clearInterval(timer);
		run([path.join(root, 'viewer.js')]);
	}
}, 250);
