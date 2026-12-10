'use strict';

const net = require('node:net');
const fs = require('node:fs');

const PORT = 31234;
const HOST = '127.0.0.1';
const FILE = '/var/lib/tcp-logger/received.log';
const MAX_LINE = 4096;

// Open an existing file in append mode, without creating it.
const fd = fs.openSync(
    FILE,
    fs.constants.O_WRONLY | fs.constants.O_APPEND
);

const server = net.createServer((socket) => {
    let buffer = '';

    socket.setEncoding('utf8');
    socket.setTimeout(30000);

    socket.on('data', (data) => {
        buffer += data;
        let newline;

        while ((newline = buffer.indexOf('\n')) !== -1) {
            if (newline > MAX_LINE) {
                socket.destroy();
                return;
            }

            const line = buffer.slice(0, newline);
            buffer = buffer.slice(newline + 1);

            try {
                fs.writeFileSync(fd, line + '\n');
            } catch (error) {
                console.error('Write error:', error.message);
                socket.destroy();
                return;
            }
        }

        if (buffer.length > MAX_LINE) {
            socket.destroy();
        }
    });

    socket.on('timeout', () => socket.destroy());
    socket.on('error', (error) => {
        console.error('Socket error:', error.message);
    });
});

server.maxConnections = 32;

server.listen(PORT, HOST, () => {
    console.log(`TCP logger listening on ${HOST}:${PORT}`);
});
