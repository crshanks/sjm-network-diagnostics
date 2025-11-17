/**
 * New Relic Synthetics Scripted API Monitor
 * TCP Port Check
 *
 * This script checks if a TCP port is accessible and responding.
 * Use this in New Relic Synthetics as a Scripted API monitor.
 */

const net = require('net');
const assert = require('assert');

// ============================================================
// CONFIGURATION - Modify these values for your use case
// ============================================================

const HOST = 'tcp-test-server';  // Use container name for internal testing
// const HOST = 'example.com';   // Use external hostname for real testing
// const HOST = 'host.docker.internal'; // Use this to test services on macOS host

const PORT = 9999;                // Target port to check
const TIMEOUT = 10000;            // Timeout in milliseconds (10 seconds)

// ============================================================
// TCP CONNECTION CHECK
// ============================================================

console.log(`Starting TCP port check for ${HOST}:${PORT}`);
console.log(`Timeout set to ${TIMEOUT}ms`);

// Create a new TCP socket
const client = new net.Socket();

// Set timeout for the connection
client.setTimeout(TIMEOUT);

// Track connection state
let connectionSucceeded = false;
let errorOccurred = false;

// Attempt to connect
console.log(`Attempting to connect to ${HOST}:${PORT}...`);

client.connect(PORT, HOST, function() {
    console.log(`✓ Successfully connected to ${HOST}:${PORT}`);
    connectionSucceeded = true;

    // Optional: Send data to test full connectivity
    // client.write('PING');

    // Close the connection
    client.destroy();
});

// Handle timeout
client.on('timeout', function() {
    console.error(`✗ Connection timeout after ${TIMEOUT}ms`);
    errorOccurred = true;
    client.destroy();
    assert.fail(`Connection to ${HOST}:${PORT} timed out after ${TIMEOUT}ms`);
});

// Handle connection errors
client.on('error', function(error) {
    console.error(`✗ Connection error: ${error.code || 'UNKNOWN'}`);
    console.error(`Error message: ${error.message}`);
    errorOccurred = true;

    // Provide helpful error messages
    switch(error.code) {
        case 'ECONNREFUSED':
            console.error('The target port is not accepting connections. Verify the service is running.');
            break;
        case 'ETIMEDOUT':
            console.error('Connection timed out. Check network connectivity and firewall rules.');
            break;
        case 'ENOTFOUND':
            console.error('Hostname could not be resolved. Check DNS configuration.');
            break;
        case 'ENETUNREACH':
            console.error('Network is unreachable. Check routing and network configuration.');
            break;
        case 'EHOSTUNREACH':
            console.error('Host is unreachable. Check if the host is online and accessible.');
            break;
        default:
            console.error('An unexpected error occurred.');
    }

    assert.fail(`Failed to connect to ${HOST}:${PORT}: ${error.message}`);
});

// Handle connection close
client.on('close', function() {
    console.log('Connection closed');

    // Only assert success if we connected and no errors occurred
    if (connectionSucceeded && !errorOccurred) {
        console.log('✓ TCP port check completed successfully');
        assert.ok(true, 'TCP connection successful');
    }
});

// Optional: Handle data received from server
client.on('data', function(data) {
    console.log(`Received data: ${data.toString()}`);
});
