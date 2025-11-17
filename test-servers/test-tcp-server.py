#!/usr/bin/env python3
"""
Simple TCP Test Server
Listens on port 9999 and responds to connections for testing purposes.
"""

import socket
import datetime
import sys
from threading import Thread

HOST = '0.0.0.0'  # Listen on all interfaces
PORT = 9999       # Port to listen on

def handle_client(conn, addr):
    """Handle individual client connections"""
    timestamp = datetime.datetime.now().strftime('%Y-%m-%d %H:%M:%S')
    print(f'[{timestamp}] Connection from {addr[0]}:{addr[1]}')

    try:
        # Send a response
        response = f'Hello from TCP test server! Time: {timestamp}\n'
        conn.sendall(response.encode('utf-8'))

        # Optional: Receive data from client
        try:
            conn.settimeout(2.0)  # 2 second timeout for receiving
            data = conn.recv(1024)
            if data:
                print(f'[{timestamp}] Received from {addr[0]}: {data.decode("utf-8", errors="ignore")}')
        except socket.timeout:
            pass  # No data received, that's OK

    except Exception as e:
        print(f'[{timestamp}] Error handling client {addr[0]}: {e}')
    finally:
        conn.close()
        print(f'[{timestamp}] Connection closed from {addr[0]}:{addr[1]}')

def main():
    """Main server loop"""
    print('=' * 60)
    print('TCP Test Server')
    print('=' * 60)
    print(f'Listening on {HOST}:{PORT}')
    print('Press Ctrl+C to stop')
    print('=' * 60)

    # Create socket
    server_socket = socket.socket(socket.AF_INET, socket.SOCK_STREAM)

    # Allow reuse of address (helpful for quick restarts)
    server_socket.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)

    try:
        # Bind and listen
        server_socket.bind((HOST, PORT))
        server_socket.listen(5)
        print(f'Server started successfully on {HOST}:{PORT}')

        # Accept connections
        while True:
            conn, addr = server_socket.accept()
            # Handle each connection in a separate thread
            client_thread = Thread(target=handle_client, args=(conn, addr))
            client_thread.daemon = True
            client_thread.start()

    except KeyboardInterrupt:
        print('\nShutting down server...')
    except Exception as e:
        print(f'Server error: {e}', file=sys.stderr)
        sys.exit(1)
    finally:
        server_socket.close()
        print('Server stopped')

if __name__ == '__main__':
    main()
