#!/usr/bin/env python3
"""
ComfyUI Stress Test - Triggers file descriptor leaks
Run this while monitoring FDs to reproduce the bug
"""

import requests
import time
import threading
import random
from concurrent.futures import ThreadPoolExecutor
import logging

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

class ComfyUIStressTester:
    def __init__(self, host="127.0.0.1", port=8188):
        self.base_url = f"http://{host}:{port}"
        self.session = requests.Session()
        
    def rapid_requests(self, num_requests=50):
        """Make rapid HTTP requests to trigger connections"""
        logger.info(f"Making {num_requests} rapid requests...")
        
        for i in range(num_requests):
            try:
                # These requests create connections that might not close properly
                response = self.session.get(f"{self.base_url}/", timeout=2)
                if i % 10 == 0:
                    logger.info(f"Request {i+1}/{num_requests} - Status: {response.status_code}")
            except Exception as e:
                logger.warning(f"Request {i+1} failed: {e}")
            
            # Small delay to create connection churn
            time.sleep(0.1)
    
    def concurrent_requests(self, num_threads=10, requests_per_thread=20):
        """Create concurrent requests to stress the server"""
        logger.info(f"Creating {num_threads} threads with {requests_per_thread} requests each...")
        
        def worker(thread_id):
            for i in range(requests_per_thread):
                try:
                    response = self.session.get(f"{self.base_url}/", timeout=5)
                    logger.info(f"Thread {thread_id} - Request {i+1} - Status: {response.status_code}")
                except Exception as e:
                    logger.warning(f"Thread {thread_id} - Request {i+1} failed: {e}")
                time.sleep(random.uniform(0.1, 0.5))
        
        with ThreadPoolExecutor(max_workers=num_threads) as executor:
            futures = [executor.submit(worker, i) for i in range(num_threads)]
            for future in futures:
                future.result()
    
    def workflow_simulation(self, num_workflows=10):
        """Simulate workflow execution requests"""
        logger.info(f"Simulating {num_workflows} workflow executions...")
        
        # Simple workflow that might trigger the bug
        workflow = {
            "1": {
                "inputs": {"text": "test prompt", "clip": ["2", 0]},
                "class_type": "CLIPTextEncode"
            },
            "2": {
                "inputs": {"clip_name1": "clip_g.safetensors", "clip_name2": "clip_l.safetensors", "type": "sdxl"},
                "class_type": "DualCLIPLoader"
            }
        }
        
        for i in range(num_workflows):
            try:
                # This creates a prompt request that might trigger websocket connections
                response = self.session.post(
                    f"{self.base_url}/prompt",
                    json={"prompt": workflow, "client_id": f"stress_test_{i}"},
                    timeout=10
                )
                logger.info(f"Workflow {i+1} - Status: {response.status_code}")
            except Exception as e:
                logger.warning(f"Workflow {i+1} failed: {e}")
            
            time.sleep(0.5)
    
    def connection_churn(self, duration_seconds=60):
        """Create connection churn for extended period"""
        logger.info(f"Creating connection churn for {duration_seconds} seconds...")
        
        start_time = time.time()
        request_count = 0
        
        while time.time() - start_time < duration_seconds:
            try:
                # Mix of different request types
                if request_count % 3 == 0:
                    response = self.session.get(f"{self.base_url}/", timeout=2)
                elif request_count % 3 == 1:
                    response = self.session.get(f"{self.base_url}/models", timeout=2)
                else:
                    response = self.session.get(f"{self.base_url}/embeddings", timeout=2)
                
                request_count += 1
                if request_count % 20 == 0:
                    logger.info(f"Made {request_count} requests, {duration_seconds - int(time.time() - start_time)}s remaining")
                
            except Exception as e:
                logger.warning(f"Request {request_count} failed: {e}")
            
            time.sleep(random.uniform(0.05, 0.2))
    
    def run_full_stress_test(self):
        """Run complete stress test to trigger the bug"""
        logger.info("=== Starting ComfyUI Stress Test ===")
        logger.info("Monitor FDs with: while true; do echo \"$(date +%H:%M:%S) - FDs: $(ls /proc/\$(pgrep -f 'python.*main.py')/fd 2>/dev/null | wc -l)\"; sleep 1; done")
        
        try:
            # Test 1: Rapid requests
            logger.info("\n--- Test 1: Rapid Requests ---")
            self.rapid_requests(100)
            time.sleep(2)
            
            # Test 2: Concurrent requests
            logger.info("\n--- Test 2: Concurrent Requests ---")
            self.concurrent_requests(15, 10)
            time.sleep(2)
            
            # Test 3: Workflow simulation
            logger.info("\n--- Test 3: Workflow Simulation ---")
            self.workflow_simulation(20)
            time.sleep(2)
            
            # Test 4: Extended connection churn
            logger.info("\n--- Test 4: Extended Connection Churn ---")
            self.connection_churn(120)  # 2 minutes
            
            logger.info("\n=== Stress Test Complete ===")
            logger.info("Check if FDs increased significantly - if so, bug was triggered!")
            
        except KeyboardInterrupt:
            logger.info("\nStress test interrupted by user")
        except Exception as e:
            logger.error(f"Stress test failed: {e}")

if __name__ == "__main__":
    tester = ComfyUIStressTester()
    tester.run_full_stress_test()
