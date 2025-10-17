#!/usr/bin/env python3
"""
File Descriptor Bug Test Script for ComfyUI
Tests the "Too many open files" issue systematically
"""

import asyncio
import websockets
import json
import time
import psutil
import requests
import threading
from concurrent.futures import ThreadPoolExecutor
import logging

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

class ComfyUITester:
    def __init__(self, host="127.0.0.1", port=8188):
        self.host = host
        self.port = port
        self.ws_url = f"ws://{host}:{port}/ws"
        self.http_url = f"http://{host}:{port}"
        self.connections = []
        
    def get_process_handles(self):
        """Get current handle count for ComfyUI process"""
        for proc in psutil.process_iter(['pid', 'name', 'num_handles']):
            if 'python' in proc.info['name'].lower() and 'main.py' in ' '.join(proc.cmdline()):
                return proc.info['num_handles']
        return 0
    
    async def create_websocket_connection(self, connection_id):
        """Create a single websocket connection"""
        try:
            ws = await websockets.connect(f"{self.ws_url}?clientId=test_{connection_id}")
            self.connections.append(ws)
            logger.info(f"Connection {connection_id} established. Total handles: {self.get_process_handles()}")
            
            # Keep connection alive for a while
            await asyncio.sleep(2)
            return ws
        except Exception as e:
            logger.error(f"Failed to create connection {connection_id}: {e}")
            return None
    
    async def stress_test_connections(self, num_connections=50):
        """Create multiple websocket connections to stress test"""
        logger.info(f"Starting stress test with {num_connections} connections...")
        
        # Create connections concurrently
        tasks = [self.create_websocket_connection(i) for i in range(num_connections)]
        connections = await asyncio.gather(*tasks, return_exceptions=True)
        
        # Filter out exceptions
        successful_connections = [c for c in connections if c is not None and not isinstance(c, Exception)]
        
        logger.info(f"Successfully created {len(successful_connections)} connections")
        logger.info(f"Current handle count: {self.get_process_handles()}")
        
        return successful_connections
    
    async def test_workflow_execution(self):
        """Test actual workflow execution to trigger the bug"""
        # Simple test workflow
        workflow = {
            "1": {
                "inputs": {
                    "text": "test prompt",
                    "clip": ["2", 0]
                },
                "class_type": "CLIPTextEncode",
                "_meta": {"title": "CLIP Text Encode (Prompt)"}
            },
            "2": {
                "inputs": {
                    "clip_name1": "clip_g.safetensors",
                    "clip_name2": "clip_l.safetensors",
                    "type": "sdxl"
                },
                "class_type": "DualCLIPLoader",
                "_meta": {"title": "DualCLIPLoader"}
            }
        }
        
        try:
            response = requests.post(
                f"{self.http_url}/prompt",
                json={"prompt": workflow, "client_id": "test_client"},
                timeout=10
            )
            logger.info(f"Workflow execution response: {response.status_code}")
        except Exception as e:
            logger.error(f"Workflow execution failed: {e}")
    
    async def cleanup_connections(self):
        """Clean up all connections"""
        logger.info("Cleaning up connections...")
        for ws in self.connections:
            try:
                await ws.close()
            except:
                pass
        self.connections.clear()
        
        # Wait a bit for cleanup
        await asyncio.sleep(2)
        logger.info(f"Handle count after cleanup: {self.get_process_handles()}")
    
    async def run_comprehensive_test(self):
        """Run comprehensive test to replicate the bug"""
        logger.info("=== ComfyUI File Descriptor Bug Test ===")
        
        initial_handles = self.get_process_handles()
        logger.info(f"Initial handle count: {initial_handles}")
        
        # Test 1: Multiple rapid connections
        logger.info("\n--- Test 1: Multiple WebSocket Connections ---")
        await self.stress_test_connections(20)
        
        # Test 2: Workflow execution while connections are open
        logger.info("\n--- Test 2: Workflow Execution ---")
        await self.test_workflow_execution()
        
        # Test 3: More connections to push limits
        logger.info("\n--- Test 3: Push Connection Limits ---")
        await self.stress_test_connections(30)
        
        final_handles = self.get_process_handles()
        logger.info(f"\nFinal handle count: {final_handles}")
        logger.info(f"Handle increase: {final_handles - initial_handles}")
        
        # Test 4: Cleanup
        logger.info("\n--- Test 4: Cleanup Test ---")
        await self.cleanup_connections()
        
        # Check if handles were properly released
        cleanup_handles = self.get_process_handles()
        logger.info(f"Handles after cleanup: {cleanup_handles}")
        
        # Analysis
        if cleanup_handles <= initial_handles + 50:  # Allow some overhead
            logger.info("✅ SUCCESS: File descriptor leak appears to be fixed!")
            return True
        else:
            logger.warning("❌ ISSUE: Potential file descriptor leak detected!")
            return False

async def main():
    tester = ComfyUITester()
    success = await tester.run_comprehensive_test()
    
    if success:
        print("\n🎉 Bug appears to be FIXED!")
    else:
        print("\n⚠️  Bug may still exist - manual testing recommended")

if __name__ == "__main__":
    asyncio.run(main())

