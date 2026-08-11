import subprocess
import sys
import time
import os
import urllib.request

def is_server_running(url="http://127.0.0.1:5000/health"):
    try:
        with urllib.request.urlopen(url, timeout=2) as resp:
            return resp.getcode() == 200
    except Exception:
        return False

def main():
    print("Starting PDD AI Triage System Baseline Load Test Orchestrator...")
    backend_dir = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "backend"))
    load_test_dir = os.path.dirname(__file__)

    server_process = None

    if not is_server_running():
        print(f"Launching Flask API Server from {backend_dir}...")
        server_process = subprocess.Popen(
            [sys.executable, "app.py"],
            cwd=backend_dir,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE
        )
        print("Waiting for server startup...")
        time.sleep(3)
        for _ in range(10):
            if is_server_running():
                print("Flask API Server is online and ready for load testing.")
                break
            time.sleep(1)
    else:
        print("Backend Flask API Server is already running on http://127.0.0.1:5000.")

    try:
        print("Executing 1-Minute Baseline Load Test with 100 Virtual Users...")
        runner_script = os.path.join(load_test_dir, "run_load_test.py")
        subprocess.run([sys.executable, runner_script], check=True)
    finally:
        if server_process:
            print("Terminating background test Flask server...")
            server_process.terminate()
            try:
                server_process.wait(timeout=5)
            except Exception:
                server_process.kill()
            print("Test server shutdown complete.")

if __name__ == "__main__":
    main()
