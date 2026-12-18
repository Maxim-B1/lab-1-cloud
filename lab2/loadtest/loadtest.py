import os, sys, time, json, random, threading
import urllib.request, urllib.error
from concurrent.futures import ThreadPoolExecutor

BASE_URL = os.getenv("TARGET_URL", sys.argv[1] if len(sys.argv) > 1 else "").rstrip("/")
MAX_USERS = int(os.getenv("MAX_USERS", "20"))
RAMP_UP_SEC = int(os.getenv("RAMP_UP_SEC", "150"))
STEADY_SEC = int(os.getenv("STEADY_SEC", "300"))
RAMP_DOWN_SEC = int(os.getenv("RAMP_DOWN_SEC", "120"))

if not BASE_URL:
    print("Usage: python3 loadtest/loadtest.py <BASE_URL>")
    sys.exit(1)

latencies, errors, total_requests, active_users = [], 0, 0, 0
lock = threading.Lock()
stop_event = threading.Event()
def do_request(method, path, payload=None):
    global errors, total_requests
    url = f"{BASE_URL}{path}"
    data = json.dumps(payload).encode("utf-8") if payload else None
    headers = {"Content-Type": "application/json"} if payload else {}
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    t0 = time.perf_counter()
    status, resp_body = 0, ""
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            status = resp.status
            resp_body = resp.read().decode("utf-8")
    except urllib.error.HTTPError as e:
        status = e.code
    except Exception:
        status = 0
    dt_ms = (time.perf_counter() - t0) * 1000.0
    with lock:
        total_requests += 1
        latencies.append(dt_ms)
        if status < 200 or status >= 400:
            errors += 1
    return status, resp_body
def virtual_user(user_id):
    while not stop_event.is_set():
        if user_id >= active_users:
            time.sleep(0.5)
            continue
        status, body = do_request("POST", "/drugs/", {
            "drug_name": f"LoadTestDrug-{user_id}-{random.randint(1000,9999)}",
            "category_id": 1, "manufacturer_id": 1, "description": "Load test"
        })
        created_id = 1
        if status == 201 and body:
            try:
                created_id = json.loads(body).get("created_id", 1)
            except Exception:
                pass
        for ep in ["/drugs/", f"/drugs/{created_id}", "/drugs/", "/categories/", "/manufacturers/", "/drugs/", "/drugs/manufacturers", "/drugs/", "/drugs/with-ingredients"]:
            if stop_event.is_set() or user_id >= active_users:
                break
            do_request("GET", ep)
            time.sleep(0.05)

def percentile(sorted_data, p):
    return sorted_data[min(int(len(sorted_data) * p), len(sorted_data) - 1)] if sorted_data else 0.0

print(f"=== Старт тесту на {BASE_URL} (N={MAX_USERS}) ===")
executor = ThreadPoolExecutor(max_workers=MAX_USERS)
for i in range(MAX_USERS):
    executor.submit(virtual_user, i)

start_time = time.time()
total_duration = RAMP_UP_SEC + STEADY_SEC + RAMP_DOWN_SEC
try:
    while True:
        elapsed = time.time() - start_time
        if elapsed >= total_duration:
            break
        if elapsed < RAMP_UP_SEC:
            phase, active_users = "RAMP-UP", max(1, int((elapsed / RAMP_UP_SEC) * MAX_USERS))
        elif elapsed < RAMP_UP_SEC + STEADY_SEC:
            phase, active_users = "STEADY", MAX_USERS
        else:
            phase, active_users = "RAMP-DOWN", max(0, int(((total_duration - elapsed) / RAMP_DOWN_SEC) * MAX_USERS))
        if int(elapsed) % 15 == 0:
            print(f"[{int(elapsed):3d}s/{total_duration}s] {phase:9s} | Users: {active_users:2d} | Reqs: {total_requests} | Err: {errors}")
        time.sleep(1)
finally:
    stop_event.set()
    executor.shutdown(wait=False)

dt = time.time() - start_time
latencies.sort()
print(f"\n=== ЗВІТ ===\nЧас: {dt:.1f}с | Запитів: {total_requests} | RPS: {total_requests/dt:.2f} | Помилки: {(errors/total_requests*100 if total_requests else 0):.2f}% ({errors})")
print(f"p50: {percentile(latencies, 0.50):.2f} мс | p95: {percentile(latencies, 0.95):.2f} мс | p99: {percentile(latencies, 0.99):.2f} мс")
