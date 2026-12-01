"""Simule l'iPhone pour le mode Every X (protocole v2). Usage : python3 simulate_everyx.py <chemin vers shell(.exe)>"""
import json, subprocess, sys, time

SHELL = sys.argv[1] if len(sys.argv) > 1 else "shell"
STEPS = ["Row 500 m", "20 Wall Balls", "15 Burpees"]

def send(**kw):
    payload = {"type": "workout_state", "mode": "everyx", "isPaused": False, **kw}
    r = subprocess.run([SHELL, "send-message", json.dumps(payload)], capture_output=True, text=True, timeout=5)
    out = (r.stdout + r.stderr).strip()
    if r.returncode != 0 or out:
        print("code", r.returncode, "|", out[:300])

for s in range(1, 4):
    for i, title in enumerate(STEPS, 1):
        for t in range(30):
            send(setIndex=s, setCount=3, stepIndex=i, stepCount=3, stepTitle=title,
                 duration=300, remaining=300 - (i - 1) * 30 - t, resting=False,
                 metrics=[{"l": "CAL", "v": str(t)}, {"l": "PACE", "v": "1:52"}, {"l": "WATTS", "v": "210"}])
            time.sleep(1)
    for t in range(10):
        send(setIndex=s, setCount=3, stepIndex=0, stepCount=3, stepTitle="", duration=300,
             remaining=10 - t, resting=True, metrics=[])
        time.sleep(1)
