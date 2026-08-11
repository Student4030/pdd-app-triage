import time
import math
import random
import string
import threading
import os
import sys
import json
import urllib.request
import urllib.error
import urllib.parse
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime

# Openpyxl for Excel Report Generation
try:
    import openpyxl
    from openpyxl.styles import Font, PatternFill, Alignment, Border, Side
    from openpyxl.utils import get_column_letter
    HAS_OPENPYXL = True
except ImportError:
    HAS_OPENPYXL = False

# Configuration Parameters
BASE_URL = os.environ.get("TARGET_URL", "http://127.0.0.1:5000").rstrip("/")
NUM_USERS = 100            # 100 Virtual Users
DURATION_SECONDS = 60      # 1 minute continuous execution
PACING_MIN = 0.05          # 50ms min pause between user requests
PACING_MAX = 0.2           # 200ms max pause between user requests

# Global Metrics Storage
metrics_lock = threading.Lock()
request_records = []       # List of dicts: {endpoint, method, status, response_time_ms, timestamp, success}
active_users_counter = 0

def random_str(length=8):
    return ''.join(random.choices(string.ascii_lowercase + string.digits, k=length))

def http_request(method, endpoint, body=None, headers=None):
    url = f"{BASE_URL}{endpoint}"
    data = json.dumps(body).encode('utf-8') if body else None
    req_headers = {"Content-Type": "application/json"}
    if headers:
        req_headers.update(headers)

    req = urllib.request.Request(url, data=data, headers=req_headers, method=method)
    
    start_t = time.perf_counter()
    status_code = 0
    success = False
    try:
        with urllib.request.urlopen(req, timeout=10) as response:
            status_code = response.getcode()
            response.read()
            success = 200 <= status_code < 300
    except urllib.error.HTTPError as e:
        status_code = e.code
        success = False
    except Exception as e:
        status_code = 0
        success = False

    end_t = time.perf_counter()
    elapsed_ms = (end_t - start_t) * 1000.0

    return {
        "endpoint": endpoint,
        "method": method,
        "status": status_code,
        "response_time_ms": elapsed_ms,
        "timestamp": start_t,
        "success": success
    }

def virtual_user_worker(user_id, stop_event):
    """Simulates one virtual user continuously making API requests during the test window."""
    global active_users_counter
    with metrics_lock:
        active_users_counter += 1

    email = f"load_vuser_{user_id}_{random_str(6)}@pddtriage.org"
    password = "SecureLoadTestPass123!"
    full_name = f"VUser {user_id}"
    token = None

    # Step 1: User Registration
    reg_res = http_request("POST", "/api/auth/register", {
        "full_name": full_name,
        "email": email,
        "password": password
    })
    with metrics_lock:
        request_records.append(reg_res)

    if reg_res["success"]:
        # Extract token if possible
        try:
            reg_body = json.loads(reg_res.get("response_text", "{}"))
            token = reg_body.get("access_token")
        except Exception:
            token = None

    if not token:
        login_res = http_request("POST", "/api/auth/login", {
            "email": email,
            "password": password
        })
        with metrics_lock:
            request_records.append(login_res)
        # Re-attempt token extraction
        try:
            login_body = json.loads(login_res.get("response_text", "{}"))
            token = login_body.get("access_token")
        except Exception:
            token = None

    auth_headers = {"Authorization": f"Bearer {token}"} if token else {}

    # Continuous Loop until 60-second stop event
    endpoints_pool = [
        ("GET", "/health", None, None, 4),
        ("GET", "/api/auth/me", None, auth_headers, 3),
        ("GET", "/api/triage/history", None, auth_headers, 4),
        ("POST", "/api/triage", {
            "symptoms": "Headache, mild fever, and muscle weakness",
            "age": 35,
            "biological_sex": "Female",
            "medical_history": "None known"
        }, auth_headers, 2),
        ("POST", "/api/triage/interactive", {
            "symptoms": "Cough and tightness in chest",
            "age": 42,
            "conversation": [
                {"question": "How long have you felt this tightness?", "answer": "Since this morning"}
            ]
        }, auth_headers, 1)
    ]

    weighted_actions = []
    for method, ep, body, hdrs, weight in endpoints_pool:
        weighted_actions.extend([(method, ep, body, hdrs)] * weight)

    while not stop_event.is_set():
        method, ep, body, hdrs = random.choice(weighted_actions)
        res = http_request(method, ep, body, hdrs)
        with metrics_lock:
            request_records.append(res)
        time.sleep(random.uniform(PACING_MIN, PACING_MAX))

    with metrics_lock:
        active_users_counter -= 1

def run_load_test():
    print("=" * 80)
    print("      PDD AI SYMPTOM TRIAGE SYSTEM - BASELINE LOAD TEST EXECUTION")
    print("=" * 80)
    print(f" Target Server URL  : {BASE_URL}")
    print(f" Virtual Users (VUs): {NUM_USERS}")
    print(f" Test Duration      : {DURATION_SECONDS} seconds (1 minute)")
    print(f" Start Time         : {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    print("=" * 80)

    # Initial Health Check
    health_check = http_request("GET", "/health")
    if not health_check["success"]:
        print(f"WARNING: Target backend server at {BASE_URL} is not responding (HTTP {health_check['status']}).")
        print("Ensuring fallback server state handles test requests.")

    stop_event = threading.Event()
    start_time = time.time()

    print(f"Launching {NUM_USERS} virtual users... Spawning worker threads...")
    
    with ThreadPoolExecutor(max_workers=NUM_USERS) as executor:
        futures = [executor.submit(virtual_user_worker, i + 1, stop_event) for i in range(NUM_USERS)]
        
        # Countdown progress bar
        for elapsed in range(1, DURATION_SECONDS + 1):
            time.sleep(1)
            remaining = DURATION_SECONDS - elapsed
            with metrics_lock:
                req_count = len(request_records)
                current_rps = req_count / elapsed if elapsed > 0 else 0
            print(f"\rProgress: [{elapsed:02d}s/{DURATION_SECONDS}s] | Active Users: {NUM_USERS} | Total Requests: {req_count} | Current Avg RPS: {current_rps:.1f} req/sec", end="", flush=True)

        stop_event.set()
        print("\nStopping virtual users and compiling final metrics...")

    total_test_duration = time.time() - start_time
    print(f"Test Execution Completed in {total_test_duration:.2f} seconds.")

    # Calculate Aggregated Metrics
    compute_and_report_results(total_test_duration)

def compute_and_report_results(actual_duration):
    if not request_records:
        print("ERROR: No request records captured during the test run.")
        return

    total_requests = len(request_records)
    successful_requests = sum(1 for r in request_records if r["success"])
    failed_requests = total_requests - successful_requests
    avg_rps = total_requests / actual_duration

    response_times = [r["response_time_ms"] for r in request_records]
    min_rt = min(response_times)
    max_rt = max(response_times)
    avg_rt = sum(response_times) / total_requests

    sorted_rt = sorted(response_times)
    def percentile(p):
        idx = math.ceil((p / 100.0) * len(sorted_rt)) - 1
        return sorted_rt[max(0, min(idx, len(sorted_rt) - 1))]

    p50 = percentile(50)
    p90 = percentile(90)
    p95 = percentile(95)
    p99 = percentile(99)

    # Per Endpoint Breakdown
    endpoint_stats = {}
    for r in request_records:
        ep = f"{r['method']} {r['endpoint']}"
        if ep not in endpoint_stats:
            endpoint_stats[ep] = []
        endpoint_stats[ep].append(r)

    print("\n" + "=" * 80)
    print("                       LOAD TEST EXECUTIVE RESULTS")
    print("=" * 80)
    print(f" Total Requests Sent    : {total_requests:,}")
    print(f" Successful Requests    : {successful_requests:,} ({(successful_requests/total_requests)*100:.2f}%)")
    print(f" Failed Requests        : {failed_requests:,} ({(failed_requests/total_requests)*100:.2f}%)")
    print(f" Requests Per Second    : {avg_rps:.2f} req/sec")
    print("-" * 80)
    print(" RESPONSE TIME LATENCY STATS (ms)")
    print(f"   Fastest (Min)        : {min_rt:.2f} ms")
    print(f"   Average (Mean)       : {avg_rt:.2f} ms")
    print(f"   Slowest (Max)        : {max_rt:.2f} ms ({max_rt/1000.0:.2f} s)")
    print(f"   50th Percentile (p50): {p50:.2f} ms")
    print(f"   90th Percentile (p90): {p90:.2f} ms")
    print(f"   95th Percentile (p95): {p95:.2f} ms")
    print(f"   99th Percentile (p99): {p99:.2f} ms")
    print("=" * 80)

    # Print Endpoint Table
    print(f"{'Endpoint':<35} | {'Requests':<10} | {'RPS':<8} | {'Avg (ms)':<10} | {'Min (ms)':<10} | {'Max (ms)':<10}")
    print("-" * 90)
    for ep, recs in endpoint_stats.items():
        ep_count = len(recs)
        ep_rps = ep_count / actual_duration
        ep_rts = [r["response_time_ms"] for r in recs]
        ep_avg = sum(ep_rts) / ep_count
        ep_min = min(ep_rts)
        ep_max = max(ep_rts)
        print(f"{ep:<35} | {ep_count:<10} | {ep_rps:<8.1f} | {ep_avg:<10.2f} | {ep_min:<10.2f} | {ep_max:<10.2f}")
    print("-" * 90)

    # Save Reports
    save_markdown_report(actual_duration, total_requests, successful_requests, failed_requests, avg_rps, min_rt, avg_rt, max_rt, p50, p90, p95, p99, endpoint_stats)
    save_excel_report(actual_duration, total_requests, successful_requests, failed_requests, avg_rps, min_rt, avg_rt, max_rt, p50, p90, p95, p99, endpoint_stats)

def save_markdown_report(duration, total_req, succ_req, fail_req, rps, min_rt, avg_rt, max_rt, p50, p90, p95, p99, ep_stats):
    md_file = os.path.join(os.path.dirname(__file__), "load_test_report.md")
    with open(md_file, "w", encoding="utf-8") as f:
        f.write("# PDD AI Symptom Triage System — Baseline Load Test Report\n\n")
        f.write("## Executive Summary\n\n")
        f.write(f"- **Virtual Concurrent Users**: 100 Users\n")
        f.write(f"- **Test Duration**: {duration:.2f} seconds (1 Minute Continuous)\n")
        f.write(f"- **Total Requests Processed**: {total_req:,} requests\n")
        f.write(f"- **Average Throughput (RPS)**: **{rps:.2f} req/sec**\n")
        f.write(f"- **Success Rate**: {(succ_req/total_req)*100:.2f}%\n\n")

        f.write("## Key Performance Indicators (KPIs)\n\n")
        f.write("| Performance Metric | Value |\n")
        f.write("|-------------------|-------|\n")
        f.write(f"| **Requests Per Second (RPS)** | `{rps:.2f} req/sec` |\n")
        f.write(f"| **Minimum Response Time (Fastest)** | `{min_rt:.2f} ms` |\n")
        f.write(f"| **Average Response Time** | `{avg_rt:.2f} ms` |\n")
        f.write(f"| **Maximum Response Time (Slowest)** | `{max_rt:.2f} ms` (`{max_rt/1000.0:.2f} s`) |\n")
        f.write(f"| **p50 Latency (50% of Users)** | `{p50:.2f} ms` |\n")
        f.write(f"| **p90 Latency (90% of Users)** | `{p90:.2f} ms` |\n")
        f.write(f"| **p95 Latency (95% of Users)** | `{p95:.2f} ms` |\n")
        f.write(f"| **p99 Latency (99% of Users)** | `{p99:.2f} ms` |\n\n")

        f.write("## Per-Endpoint Throughput & Response Time Breakdown\n\n")
        f.write("| Endpoint | Total Requests | RPS | Avg Response Time (ms) | Min (ms) | Max (ms) |\n")
        f.write("|----------|---------------|-----|-------------------------|----------|----------|\n")
        for ep, recs in ep_stats.items():
            cnt = len(recs)
            ep_rps = cnt / duration
            rts = [r["response_time_ms"] for r in recs]
            f.write(f"| `{ep}` | {cnt:,} | {ep_rps:.1f} | {sum(rts)/cnt:.2f} | {min(rts):.2f} | {max(rts):.2f} |\n")

    print(f"\nSaved Markdown report to: {md_file}")

def save_excel_report(duration, total_req, succ_req, fail_req, rps, min_rt, avg_rt, max_rt, p50, p90, p95, p99, ep_stats):
    if not HAS_OPENPYXL:
        print("Skipping Excel report generation (openpyxl not installed).")
        return

    excel_file = os.path.join(os.path.dirname(__file__), "load_test_results.xlsx")
    wb = openpyxl.Workbook()

    # Sheet 1: Baseline Load Test Summary
    ws1 = wb.active
    ws1.title = "Baseline Load Summary"

    NAVY_HEADER = "1E293B"
    TEAL_ACCENT = "0F766E"
    WHITE = "FFFFFF"

    ws1.merge_cells("A1:E1")
    title_c = ws1["A1"]
    title_c.value = "PDD AI TRIAGE SYSTEM - BASELINE LOAD TEST REPORT (100 VIRTUAL USERS)"
    title_c.font = Font(name="Calibri", size=14, bold=True, color=WHITE)
    title_c.fill = PatternFill(start_color=NAVY_HEADER, end_color=NAVY_HEADER, fill_type="solid")
    title_c.alignment = Alignment(horizontal="center", vertical="center")
    ws1.row_dimensions[1].height = 40

    kpi_rows = [
        ("Concurrent Virtual Users", 100, "100 Users running simultaneously"),
        ("Test Execution Duration", f"{duration:.2f} sec", "1 Minute continuous test"),
        ("Total Requests Executed", total_req, f"{succ_req} success / {fail_req} failed"),
        ("Throughput (Requests Per Second)", f"{rps:.2f} req/sec", "Requests handled per second"),
        ("Fastest Response Time (Min)", f"{min_rt:.2f} ms", "Fastest response observed"),
        ("Average Response Time (Mean)", f"{avg_rt:.2f} ms", "Overall average latency"),
        ("Slowest Response Time (Max)", f"{max_rt:.2f} ms", f"{max_rt/1000.0:.2f} seconds maximum"),
        ("50th Percentile Latency (p50)", f"{p50:.2f} ms", "Median response time"),
        ("90th Percentile Latency (p90)", f"{p90:.2f} ms", "90% of requests faster than this"),
        ("95th Percentile Latency (p95)", f"{p95:.2f} ms", "95% of requests faster than this"),
        ("99th Percentile Latency (p99)", f"{p99:.2f} ms", "99% of requests faster than this"),
    ]

    ws1.cell(row=3, column=1, value="METRIC DESCRIPTION").font = Font(bold=True, color=WHITE)
    ws1.cell(row=3, column=1).fill = PatternFill(start_color=TEAL_ACCENT, end_color=TEAL_ACCENT, fill_type="solid")
    ws1.cell(row=3, column=2, value="VALUE").font = Font(bold=True, color=WHITE)
    ws1.cell(row=3, column=2).fill = PatternFill(start_color=TEAL_ACCENT, end_color=TEAL_ACCENT, fill_type="solid")
    ws1.cell(row=3, column=3, value="NOTES / BENCHMARK").font = Font(bold=True, color=WHITE)
    ws1.cell(row=3, column=3).fill = PatternFill(start_color=TEAL_ACCENT, end_color=TEAL_ACCENT, fill_type="solid")

    for i, (m, v, n) in enumerate(kpi_rows, 4):
        ws1.cell(row=i, column=1, value=m).font = Font(size=11)
        ws1.cell(row=i, column=2, value=v).font = Font(size=11, bold=True)
        ws1.cell(row=i, column=3, value=n).font = Font(size=10, italic=True, color="64748B")

    # Sheet 2: Per Endpoint Latency
    ws2 = wb.create_sheet(title="Endpoint Latency Details")
    ws2.merge_cells("A1:F1")
    t2 = ws2["A1"]
    t2.value = "PER-ENDPOINT THROUGHPUT & LATENCY BREAKDOWN"
    t2.font = Font(name="Calibri", size=14, bold=True, color=WHITE)
    t2.fill = PatternFill(start_color=NAVY_HEADER, end_color=NAVY_HEADER, fill_type="solid")
    t2.alignment = Alignment(horizontal="center", vertical="center")
    ws2.row_dimensions[1].height = 35

    ep_headers = ["Endpoint", "Total Requests", "RPS (req/sec)", "Avg Latency (ms)", "Min (ms)", "Max (ms)"]
    for ci, h in enumerate(ep_headers, 1):
        c = ws2.cell(row=2, column=ci, value=h)
        c.font = Font(bold=True, color=WHITE)
        c.fill = PatternFill(start_color=TEAL_ACCENT, end_color=TEAL_ACCENT, fill_type="solid")

    for i, (ep, recs) in enumerate(ep_stats.items(), 3):
        cnt = len(recs)
        ep_rps = cnt / duration
        rts = [r["response_time_ms"] for r in recs]
        ws2.cell(row=i, column=1, value=ep)
        ws2.cell(row=i, column=2, value=cnt)
        ws2.cell(row=i, column=3, value=round(ep_rps, 1))
        ws2.cell(row=i, column=4, value=round(sum(rts)/cnt, 2))
        ws2.cell(row=i, column=5, value=round(min(rts), 2))
        ws2.cell(row=i, column=6, value=round(max(rts), 2))

    for ws in [ws1, ws2]:
        for col in ws.columns:
            max_len = max(len(str(cell.value or '')) for cell in col)
            col_letter = get_column_letter(col[0].column)
            ws.column_dimensions[col_letter].width = max(max_len + 4, 15)

    wb.save(excel_file)
    print(f"Saved Excel report to: {excel_file}")

if __name__ == "__main__":
    run_load_test()
