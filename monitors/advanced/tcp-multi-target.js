/**
 * New Relic Synthetics Scripted API Monitor
 * Advanced TCP Port Check with Multiple Targets
 *
 * This script checks multiple TCP endpoints and provides detailed diagnostics.
 */

const net = require('net');
const assert = require('assert');

// ============================================================
// CONFIGURATION
// ============================================================

const TARGETS = [
    { host: 'tcp-test-server', port: 9999, name: 'Internal Test Server' },
    { host: 'http-test-server', port: 80, name: 'HTTP Test Server' },
    // Add more targets as needed
    // { host: 'example.com', port: 443, name: 'External HTTPS' },
];

const TIMEOUT = 10000;  // 10 seconds per connection

// ============================================================
// TCP CHECK FUNCTION
// ============================================================

function checkTcpPort(target) {
    return new Promise((resolve, reject) => {
        const startTime = Date.now();
        const client = new net.Socket();

        client.setTimeout(TIMEOUT);

        console.log(`[${target.name}] Checking ${target.host}:${target.port}...`);

        client.connect(target.port, target.host, function() {
            const duration = Date.now() - startTime;
            console.log(`[${target.name}] ✓ Connected successfully in ${duration}ms`);
            client.destroy();
            resolve({
                target: target.name,
                host: target.host,
                port: target.port,
                success: true,
                duration: duration
            });
        });

        client.on('timeout', function() {
            const duration = Date.now() - startTime;
            console.error(`[${target.name}] ✗ Timeout after ${duration}ms`);
            client.destroy();
            reject({
                target: target.name,
                host: target.host,
                port: target.port,
                success: false,
                error: 'TIMEOUT',
                duration: duration
            });
        });

        client.on('error', function(error) {
            const duration = Date.now() - startTime;
            console.error(`[${target.name}] ✗ Error: ${error.code} - ${error.message}`);
            reject({
                target: target.name,
                host: target.host,
                port: target.port,
                success: false,
                error: error.code || 'UNKNOWN',
                message: error.message,
                duration: duration
            });
        });
    });
}

// ============================================================
// MAIN EXECUTION
// ============================================================

async function runChecks() {
    console.log(`Starting TCP port checks for ${TARGETS.length} target(s)`);
    console.log(`Timeout: ${TIMEOUT}ms per target`);
    console.log('---');

    const results = [];

    // Check each target sequentially
    for (const target of TARGETS) {
        try {
            const result = await checkTcpPort(target);
            results.push(result);
        } catch (error) {
            results.push(error);
        }
    }

    // Summary
    console.log('---');
    console.log('SUMMARY:');

    const successCount = results.filter(r => r.success).length;
    const failureCount = results.length - successCount;

    console.log(`Total checks: ${results.length}`);
    console.log(`Successful: ${successCount}`);
    console.log(`Failed: ${failureCount}`);

    // Detailed results
    results.forEach(result => {
        if (result.success) {
            console.log(`✓ ${result.target}: OK (${result.duration}ms)`);
        } else {
            console.log(`✗ ${result.target}: FAILED - ${result.error}`);
        }
    });

    // Assert that all checks passed
    if (failureCount > 0) {
        const failedTargets = results.filter(r => !r.success)
            .map(r => `${r.target} (${r.error})`)
            .join(', ');
        assert.fail(`${failureCount} target(s) failed: ${failedTargets}`);
    }

    assert.ok(true, 'All TCP port checks passed');
}

// Run the checks
runChecks().catch(error => {
    console.error('Fatal error:', error);
    assert.fail(error.message);
});
