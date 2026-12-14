"""A tiny stand-in agent for the local demo. It answers support questions from a fixed table.

    python agent.py --version v1 --port 8080

v1 answers ten of twelve cases. v2 fixes the two it missed and breaks one it answered,
so v2's pass rate goes up while one case regresses. Only the standard library is used,
and it listens on 127.0.0.1 only.
"""
import argparse
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

V1 = {
    "return window": "You can return items within 30 days of delivery.",
    "refund time": "Refunds reach your card 5 to 7 business days after we receive the item.",
    "shipping cost": "Standard shipping is free on orders over $50.",
    "track order": "Use the tracking link in your shipping email.",
    "change address": "You can change the address until the order ships.",
    "cancel order": "You can cancel an order until it ships.",
    "gift card": "Gift cards never expire.",
    "warranty": "Electronics carry a one-year warranty.",
    "international": "We ship to 40 countries.",
    "price match": "We match a lower price within 14 days of purchase.",
}

V2 = dict(V1)
V2.update({
    # Fixed in v2: v1 had no answer for these.
    "store pickup": "Store pickup is free and ready in two hours.",
    "student discount": "Students get 10% off with a verified school email.",
    # Broken in v2: a "friendlier" rewrite that drops the number the case checks for.
    "refund time": "Refunds are quick! You will see the money back on your card soon.",
})

AGENTS = {"v1": V1, "v2": V2}


def answer(table, prompt):
    text = prompt.lower()
    for topic, reply in table.items():
        if topic in text:
            return reply
    return "I'm not sure. Let me connect you with a person."


def handler_for(table):
    class Handler(BaseHTTPRequestHandler):
        def do_POST(self):
            length = int(self.headers.get("content-length", 0))
            body = json.loads(self.rfile.read(length) or b"{}")
            reply = json.dumps({"result": answer(table, str(body.get("prompt", "")))}).encode()
            self.send_response(200)
            self.send_header("content-type", "application/json")
            self.send_header("content-length", str(len(reply)))
            self.end_headers()
            self.wfile.write(reply)

        def log_message(self, *args):
            pass

    return Handler


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--version", choices=sorted(AGENTS), default="v1")
    parser.add_argument("--port", type=int, default=8080)
    args = parser.parse_args()
    ThreadingHTTPServer(("127.0.0.1", args.port), handler_for(AGENTS[args.version])).serve_forever()
