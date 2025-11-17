/**
 * New Relic Synthetics Scripted API Monitor
 * Comprehensive TCP Port Check - Internal and External
 *
 * This script tests BOTH internal (Docker network) and external connectivity
 * to validate that network configuration doesn't break external access.
 */

const net = require('net');
const assert = require('assert');

// ============================================================
// CONFIGURATION
// ============================================================

const TESTS = [
    // Internal test - Docker network service
    {
        name: 'Internal TCP Server',
        host: 'tcp-test-server',
        port: 9999,
        timeout: 10000,
        critical: true  // Fail the monitor if this fails
    },
    // Internal HTTP test
    {
        name: 'Internal HTTP Server',
        host: 'http-test-server',
        port: 80,
        timeout: 10000,
        critical: true
    },
    // External test - Public service
    {
        name: 'External HTTPS (Google)',
        host: 'google.com',
        port: 443,
        timeout: 10000,
        critical: true  // Critical - validates external access still works
    },
    // External test - Cloudflare DNS
    {
        name: 'External DNS (Cloudflare)',
        host: '1.1.1.1',
        port: 53,
        timeout: 10000,
        critical: false  // Non-critical
    }
];

// ============================================================
// TCP CHECK FUNCTION
// ============================================================

function checkTcpPort(test) {
    return new Promise((resolve, reject) => {
        const startTime = Date.now();
        const client = new net.Socket();

        client.setTimeout(test.timeout);

        console.log(`[${test.name}] Testing ${test.host}:${test.port}...`);

        client.connect(test.port, test.host, function() {
            const duration = Date.now() - startTime;
            console.log(`[${test.name}] ✓ Connected successfully in ${duration}ms`);
            client.destroy();
            resolve({
                name: test.name,
                host: test.host,
                port: test.port,
                success: true,
                duration: duration,
                critical: test.critical
            });
        });

        client.on('timeout', function() {
            const duration = Date.now() - startTime;
            console.error(`[${test.name}] ✗ Timeout after ${duration}ms`);
            client.destroy();
            reject({
                name: test.name,
                host: test.host,
                port: test.port,
                success: false,
                error: 'TIMEOUT',
                duration: duration,
                critical: test.critical
            });
        });

        client.on('error', function(error) {
            const duration = Date.now() - startTime;
            console.error(`[${test.name}] ✗ Error: ${error.code} - ${error.message}`);
            reject({
                name: test.name,
                host: test.host,
                port: test.port,
                success: false,
                error: error.code || 'UNKNOWN',
                message: error.message,
                duration: duration,
                critical: test.critical
            });
        });
    });
}

// ============================================================
// MAIN EXECUTION
// ============================================================

async function runAllTests() {
    console.log('========================================');
    console.log('COMPREHENSIVE TCP PORT CHECK');
    console.log('========================================');
    console.log(`Running ${TESTS.length} test(s)...`);
    console.log('');

    const results = [];

    // Run all tests sequentially
    for (const test of TESTS) {
        try {
            const result = await checkTcpPort(test);
            results.push(result);
        } catch (error) {
            results.push(error);
        }
        console.log(''); // Blank line between tests
    }

    // ============================================================
    // ANALYSIS AND SUMMARY
    // ============================================================

    console.log('========================================');
    console.log('TEST RESULTS SUMMARY');
    console.log('========================================');

    const internalTests = results.filter(r => r.host.includes('-test-server'));
    const externalTests = results.filter(r => !r.host.includes('-test-server'));

    const internalSuccess = internalTests.filter(r => r.success).length;
    const externalSuccess = externalTests.filter(r => r.success).length;

    console.log('');
    console.log('INTERNAL SERVICES (Docker Network):');
    console.log(`  Total: ${internalTests.length}`);
    console.log(`  Passed: ${internalSuccess}`);
    console.log(`  Failed: ${internalTests.length - internalSuccess}`);

    console.log('');
    console.log('EXTERNAL SERVICES (Internet):');
    console.log(`  Total: ${externalTests.length}`);
    console.log(`  Passed: ${externalSuccess}`);
    console.log(`  Failed: ${externalTests.length - externalSuccess}`);

    console.log('');
    console.log('DETAILED RESULTS:');
    results.forEach(result => {
        const status = result.success ? '✓ PASS' : '✗ FAIL';
        const critical = result.critical ? '[CRITICAL]' : '[NON-CRITICAL]';
        const duration = result.duration ? `${result.duration}ms` : 'N/A';
        const error = result.error ? ` (${result.error})` : '';

        console.log(`  ${status} ${critical} ${result.name}: ${result.host}:${result.port} - ${duration}${error}`);
    });

    // ============================================================
    // NETWORK CONFIGURATION DIAGNOSIS
    // ============================================================

    console.log('');
    console.log('========================================');
    console.log('NETWORK CONFIGURATION ANALYSIS');
    console.log('========================================');

    const allInternalFailed = internalTests.length > 0 && internalSuccess === 0;
    const allExternalFailed = externalTests.length > 0 && externalSuccess === 0;
    const someInternalFailed = internalSuccess > 0 && internalSuccess < internalTests.length;
    const someExternalFailed = externalSuccess > 0 && externalSuccess < externalTests.length;

    if (allInternalFailed && allExternalFailed) {
        console.log('');
        console.log('⚠️  ALL TESTS FAILED');
        console.log('Diagnosis: Complete network isolation or DNS failure');
        console.log('Likely causes:');
        console.log('  - No network access from monitor containers');
        console.log('  - DNS not configured');
        console.log('  - Docker network misconfiguration');
    } else if (allInternalFailed && externalSuccess > 0) {
        console.log('');
        console.log('⚠️  INTERNAL TESTS FAILED, EXTERNAL PASSED');
        console.log('Diagnosis: Monitor containers not on correct Docker network');
        console.log('Solution: Configure MINION_DOCKER_RUNNER_NETWORK_MODE');
        console.log('Example: MINION_DOCKER_RUNNER_NETWORK_MODE=synthetics-network');
    } else if (internalSuccess > 0 && allExternalFailed) {
        console.log('');
        console.log('⚠️  INTERNAL TESTS PASSED, EXTERNAL FAILED');
        console.log('Diagnosis: No external network access from Docker network');
        console.log('Likely causes:');
        console.log('  - Firewall blocking outbound connections');
        console.log('  - Custom network without internet gateway');
        console.log('  - DNS resolution failure for external hosts');
    } else if (internalSuccess === internalTests.length && externalSuccess === externalTests.length) {
        console.log('');
        console.log('✓ ALL TESTS PASSED');
        console.log('Network configuration is correct!');
        console.log('  - Internal services accessible via Docker network');
        console.log('  - External services accessible via internet');
    } else if (someInternalFailed || someExternalFailed) {
        console.log('');
        console.log('⚠️  PARTIAL FAILURES DETECTED');
        console.log('Some services are accessible, others are not.');
        console.log('This may indicate:');
        console.log('  - Specific firewall rules blocking certain ports/hosts');
        console.log('  - Service-specific issues (not network-wide)');
        console.log('  - DNS resolution issues for specific domains');
    }

    // ============================================================
    // ASSERTION
    // ============================================================

    console.log('');
    console.log('========================================');

    // Count critical failures
    const criticalFailures = results.filter(r => !r.success && r.critical);

    if (criticalFailures.length > 0) {
        const failedNames = criticalFailures.map(r => r.name).join(', ');
        console.log('');
        console.error(`✗ MONITOR FAILED: ${criticalFailures.length} critical test(s) failed`);
        console.error(`Failed tests: ${failedNames}`);
        assert.fail(`${criticalFailures.length} critical test(s) failed: ${failedNames}`);
    } else {
        console.log('');
        console.log('✓ MONITOR PASSED: All critical tests passed');
        assert.ok(true, 'All critical TCP port checks passed');
    }
}

// Run all tests
runAllTests().catch(error => {
    console.error('');
    console.error('FATAL ERROR:', error);
    assert.fail(error.message || 'Unknown error occurred');
});
