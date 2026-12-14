"""Show interactive startup status while running the usual app in the foreground."""
import http.client
import json
import os
from pathlib import Path
import subprocess
import threading
import time

from app.server import main


def startup_timeout():
    print("Startup timed out. Check the app port and rerun preflight.", flush=True)
    # End the foreground Python process that owns the listener, even if startup hung.
    os._exit(1)


def announce_startup(port, mode, edge, timeout):
    while True:
        connection = http.client.HTTPConnection("127.0.0.1", port, timeout=0.5)
        try:
            connection.request("GET", "/api/health")
            response = connection.getresponse()
            if response.status == 200:
                health = json.loads(response.read(65536))
                if health.get("status") == "ok" and health.get("config", {}).get("provider") == mode:
                    break
        except (OSError, ValueError, AttributeError, http.client.HTTPException):
            pass
        finally:
            connection.close()
        time.sleep(0.2)
    timeout.cancel()
    url = f"http://127.0.0.1:{port}"
    print(f"Application is running and healthy at {url}", flush=True)
    if mode == "mock":
        print("Mock mode uses canned responses for the browser demo.", flush=True)
    else:
        workload = Path.cwd() / "le-scripts" / f"ai_knowledge_worker_{mode}.cs"
        print(f"Login Enterprise workload: {workload}", flush=True)
        print("In the appliance, import the C# file under Configuration > Applications.", flush=True)
        print("Add it to an Application Test for this Windows target and run the test.", flush=True)
        print("Inference and Login Enterprise execution have not been verified.", flush=True)
    print("Press Ctrl+C in this PowerShell window to stop the app.", flush=True)

    if edge:
        try:
            browser_env = dict(os.environ)
            browser_env.pop("AI_API_KEY", None)
            subprocess.Popen([edge, url], env=browser_env)
        except OSError:
            print("Could not open Edge. Open the application URL manually.", flush=True)


def run():
    port = int(os.environ["PORT"])
    mode = os.environ["AI_PROVIDER"]
    edge = os.environ.pop("PROTOTYPE_EDGE_PATH", "")
    print("Starting the prototype. Press Ctrl+C to stop.", flush=True)
    timeout = threading.Timer(15, startup_timeout)
    timeout.daemon = True
    timeout.start()
    threading.Thread(target=announce_startup, args=(port, mode, edge, timeout), daemon=True).start()
    try:
        main()
    except KeyboardInterrupt:
        pass
    except Exception:
        print("The application could not start. Rerun preflight and check the selected configuration.", flush=True)
        raise SystemExit(1) from None
    finally:
        timeout.cancel()


if __name__ == "__main__":
    run()
