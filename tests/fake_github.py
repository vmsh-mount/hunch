"""A tiny in-memory stand-in for the parts of GitHub's API that hunch uses."""
import json, re
from http.server import BaseHTTPRequestHandler
from socketserver import TCPServer
from urllib.parse import parse_qs, urlparse

REPOS = {
    "me/private": {"private": True, "has_issues": True, "archived": False},
    "me/public": {"private": False, "has_issues": True, "archived": False},
    "me/noissues": {"private": True, "has_issues": False, "archived": False},
    "me/archived": {"private": True, "has_issues": True, "archived": True},
    "me/many": {"private": True, "has_issues": True, "archived": False},
}
ISSUES = {r: [] for r in REPOS}
LABELS = {r: set() for r in REPOS}


def new(repo, title, body, labels):
    issue = {"number": len(ISSUES[repo]) + 1, "title": title, "body": body,
             "labels": [{"name": l} for l in labels], "state": "open"}
    ISSUES[repo].append(issue)
    return issue


new("me/private", "An ordinary issue", None, [])
for i in range(130):
    new("me/many", f"idea {i}", "", ["hunch"])


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def reply(self, code, data):
        body = json.dumps(data).encode()
        self.send_response(code)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def handle_any(self):
        n = int(self.headers.get("Content-Length") or 0)
        data = json.loads(self.rfile.read(n)) if n else {}
        if self.headers.get("Authorization") != "Bearer good":
            return self.reply(401, {"message": "Bad credentials"})
        url = urlparse(self.path)
        m = re.fullmatch(r"/repos/([^/]+/[^/]+)(?:/(issues|labels)(?:/([^/]+))?)?", url.path)
        if not m or m[1] not in REPOS:
            return self.reply(404, {"message": "Not Found"})
        repo, kind, key = m.groups()
        if kind is None:
            return self.reply(200, REPOS[repo])
        if kind == "labels":
            if self.command == "POST":
                LABELS[repo].add(data["name"])
                return self.reply(201, data)
            return self.reply(*((200, {"name": key}) if key in LABELS[repo] else (404, {"message": "Not Found"})))
        if key is None:
            if self.command == "POST":
                return self.reply(201, new(repo, data["title"], data["body"], data["labels"]))
            q = {k: v[0] for k, v in parse_qs(url.query).items()}
            hits = [i for i in ISSUES[repo] if i["state"] == q["state"]
                    and q["labels"] in [l["name"] for l in i["labels"]]]
            size, page = int(q["per_page"]), int(q["page"])
            return self.reply(200, hits[(page - 1) * size:page * size])
        found = [i for i in ISSUES[repo] if str(i["number"]) == key]
        if not found:
            return self.reply(404, {"message": "Not Found"})
        if self.command == "PATCH":
            if "reject me" in (data.get("title"), data.get("body")):
                return self.reply(422, {"message": "Validation Failed"})
            found[0].update(data)
        return self.reply(200, found[0])

    do_GET = do_POST = do_PATCH = handle_any


# Not HTTPServer: it looks up the host name at startup, which can take many seconds on a Mac.
server = TCPServer(("127.0.0.1", 0), Handler)
print(server.server_address[1], flush=True)
server.serve_forever()
