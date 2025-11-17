/**
 * New Relic Synthetics Scripted API Monitor
 * External TCP Port Check
 *
 * Use this to test connectivity to external services (e.g., databases, APIs)
 */

const net = require('net');
const dns = require('dns');
const assert = require('assert');

// ============================================================
// CONFIGURATION
// ============================================================

const HOST = 'google.com';  // External hostname
const PORT = 443;            // HTTPS port
const TIMEOUT = 10000;       // 10 seconds

// ============================================================
// DNS RESOLUTION CHECK
// ============================================================

function resolveDns(hostname) {
    return new Promise((resolve, reject) => {
        console.log(`Resolving DNS for ${hostname}...`);
        dns.resolve4(hostname, (err, addresses) => {
            if (err) {
                console.error(`DNS resolution failed: ${err.message}`);
                reject(err);
            } else {
                console.log(`✓ DNS resolved to: ${addresses.join(', ')}`);
                resolve(addresses);
            }
        });
    });
}

// ============================================================
// TCP CONNECTION CHECK
// ============================================================

function checkTcpPort(host, port, timeout) {
    return new Promise((resolve, reject) => {
        const startTime = Date.now();
        const client = new net.Socket();

        client.setTimeout(timeout);

        console.log(`Attempting TCP connection to ${host}:${port}...`);

        client.connect(port, host, function() {
            const duration = Date.now() - startTime;
            console.log(`✓ TCP connection established in ${duration}ms`);
            client.destroy();
            resolve({ duration });
        });

        client.on('timeout', function() {
            const duration = Date.now() - startTime;
            console.error(`✗ TCP connection timeout after ${duration}ms`);
            client.destroy();
            reject(new Error(`Connection timeout after ${duration}ms`));
        });

        client.on('error', function(error) {
            const duration = Date.now() - startTime;
            console.error(`✗ TCP connection error: ${error.code} - ${error.message}`);
            reject(error);
        });
    });
}

// ============================================================
// MAIN EXECUTION
// ============================================================

async function runDiagnostics() {
    console.log('='.repeat(50));
    console.log('TCP PORT CHECK WITH DIAGNOSTICS');
    console.log('='.repeat(50));
    console.log(`Target: ${HOST}:${PORT}`);
    console.log(`Timeout: ${TIMEOUT}ms`);
    console.log('');

    try {
        // Step 1: DNS Resolution
        console.log('Step 1: DNS Resolution');
        const addresses = await resolveDns(HOST);
        console.log('');

        // Step 2: TCP Connection
        console.log('Step 2: TCP Connection');
        const result = await checkTcpPort(HOST, PORT, TIMEOUT);
        console.log('');

        // Success
        console.log('='.repeat(50));
        console.log('✓ ALL CHECKS PASSED');
        console.log(`Connection time: ${result.duration}ms`);
        console.log('='.repeat(50));

        assert.ok(true, `Successfully connected to ${HOST}:${PORT}`);

    } catch (error) {
        console.log('');
        console.log('='.repeat(50));
        console.log('✗ CHECK FAILED');
        console.log(`Error: ${error.message}`);
        console.log('='.repeat(50));

        // Provide troubleshooting guidance
        console.log('');
        console.log('TROUBLESHOOTING:');

        if (error.code === 'ENOTFOUND') {
            console.log('- DNS resolution failed');
            console.log('- Check DNS configuration in Docker container');
            console.log('- Verify network connectivity');
        } else if (error.code === 'ETIMEDOUT' || error.message.includes('timeout')) {
            console.log('- Connection timeout occurred');
            console.log('- Check firewall rules');
            console.log('- Verify target service is running');
            console.log('- Check Docker network configuration');
        } else if (error.code === 'ECONNREFUSED') {
            console.log('- Connection refused by target');
            console.log('- Verify service is listening on specified port');
            console.log('- Check if port number is correct');
        }

        assert.fail(`Failed to connect to ${HOST}:${PORT}: ${error.message}`);
    }
}

// Run diagnostics
runDiagnostics();
