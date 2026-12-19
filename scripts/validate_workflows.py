"""Validate exported n8n workflow JSONs against hackathon compliance rules.

Checks every file in n8n/workflows/*.json for:
1. Valid JSON structure (name, nodes, connections, unique IDs, valid edge targets)
2. Zero embedded credentials or real secret patterns
3. At least one trigger node
4. At least one external service node (httpRequest)
5. At least one decision branch (if / switch)
6. Explicit error handling (onError == continueErrorOutput OR errorTrigger)
7. Reachability / non-empty JS code syntax sanity
"""

import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WF_DIR = os.path.join(ROOT, "n8n", "workflows")

SECRET_PATTERNS = [
    (re.compile(r"AIza[0-9A-Za-z\-_]{30,}"), "Possible Google/Gemini API key"),
    (re.compile(r"sk-[0-9A-Za-z]{20,}"), "Possible OpenAI API key"),
    (re.compile(r"ghp_[0-9A-Za-z]{30,}"), "Possible GitHub token"),
    (re.compile(r"xox[baprs]-[0-9A-Za-z\-]{10,}"), "Possible Slack token"),
]


def is_trigger(node_type: str) -> bool:
    t = node_type.lower()
    return (
        "webhook" in t and "respond" not in t
    ) or "trigger" in t


def is_external_service(node_type: str) -> bool:
    return node_type == "n8n-nodes-base.httpRequest"


def is_decision_branch(node_type: str) -> bool:
    return node_type in ("n8n-nodes-base.if", "n8n-nodes-base.switch")


def has_error_handling(nodes) -> bool:
    for n in nodes:
        if n.get("type") == "n8n-nodes-base.errorTrigger":
            return True
        if n.get("onError") in ("continueErrorOutput", "continueRegularOutput"):
            return True
    return False


def validate_file(path: str):
    errors = []
    warnings = []
    with open(path, "r", encoding="utf-8") as f:
        raw = f.read()

    # Check raw text for accidental secret patterns
    for pattern, label in SECRET_PATTERNS:
        if pattern.search(raw):
            errors.append(f"SECURITY: {label} detected in workflow JSON.")

    try:
        wf = json.loads(raw)
    except json.JSONDecodeError as exc:
        return [f"Invalid JSON: {exc}"], warnings, {}

    if not wf.get("name"):
        errors.append("Missing workflow 'name'.")
    nodes = wf.get("nodes")
    conns = wf.get("connections")
    if not isinstance(nodes, list) or not nodes:
        return ["Missing or empty 'nodes' array."], warnings, {}
    if not isinstance(conns, dict):
        return ["Missing or invalid 'connections' object."], warnings, {}

    seen_ids = set()
    seen_names = set()
    for n in nodes:
        nid = n.get("id")
        nname = n.get("name")
        if not nid or nid in seen_ids:
            errors.append(f"Duplicate or missing node id: {nid!r} on {nname!r}")
        seen_ids.add(nid)
        if not nname or nname in seen_names:
            errors.append(f"Duplicate or missing node name: {nname!r}")
        seen_names.add(nname)
        if "credentials" in n:
            errors.append(f"CREDENTIAL LEAK: Node {nname!r} contains a 'credentials' block.")

        if n.get("type") == "n8n-nodes-base.code":
            js = (n.get("parameters") or {}).get("jsCode", "")
            if not js.strip():
                errors.append(f"Code node {nname!r} has empty jsCode.")

    # Verify all connection source and target node names exist
    for src, port_map in conns.items():
        if src not in seen_names:
            errors.append(f"Connection source node {src!r} does not exist.")
        for port_type, branches in (port_map or {}).items():
            for branch_idx, edges in enumerate(branches or []):
                for edge in edges or []:
                    tgt = edge.get("node")
                    if tgt not in seen_names:
                        errors.append(
                            f"Connection target node {tgt!r} from {src!r}[{port_type}:{branch_idx}] does not exist."
                        )

    triggers = [n["name"] for n in nodes if is_trigger(n.get("type", ""))]
    externals = [n["name"] for n in nodes if is_external_service(n.get("type", ""))]
    branches = [n["name"] for n in nodes if is_decision_branch(n.get("type", ""))]
    err_ok = has_error_handling(nodes)

    if not triggers:
        errors.append("Missing required trigger node.")
    if not externals:
        errors.append("Missing required external service (httpRequest) node.")
    if not branches:
        errors.append("Missing required decision branch (if / switch) node.")
    if not err_ok:
        errors.append("Missing required error handling (onError / errorTrigger).")

    # Confirm respondMode: responseNode webhooks have at least one respondToWebhook node
    has_resp_node = any(n.get("type") == "n8n-nodes-base.respondToWebhook" for n in nodes)
    for n in nodes:
        if n.get("type") == "n8n-nodes-base.webhook":
            if (n.get("parameters") or {}).get("responseMode") == "responseNode" and not has_resp_node:
                errors.append(f"Webhook {n['name']!r} uses responseNode mode without Respond to Webhook node.")

    # Warn if any non-trigger node has zero incoming connections
    incoming = set()
    for port_map in conns.values():
        for branches_list in (port_map or {}).values():
            for edges in branches_list or []:
                for edge in edges or []:
                    incoming.add(edge.get("node"))
    for n in nodes:
        if n["name"] not in triggers and n["name"] not in incoming:
            warnings.append(f"Node {n['name']!r} has no incoming connections.")

    stats = {
        "name": wf.get("name"),
        "nodes": len(nodes),
        "triggers": len(triggers),
        "externalServices": len(externals),
        "decisionBranches": len(branches),
        "errorHandling": err_ok,
    }
    return errors, warnings, stats


def main():
    files = sorted(glob.glob(os.path.join(WF_DIR, "*.json")))
    if not files:
        print(f"ERROR: No workflow JSON files found in {WF_DIR}")
        return 1

    failed = False
    print(f"Validating {len(files)} n8n workflow file(s) in {WF_DIR}\n")
    for path in files:
        base = os.path.basename(path)
        errs, warns, stats = validate_file(path)
        status = "PASS" if not errs else "FAIL"
        print(f"[{status}] {base}")
        if stats:
            print(
                f"       {stats['name']} | nodes={stats['nodes']} "
                f"triggers={stats['triggers']} external={stats['externalServices']} "
                f"branches={stats['decisionBranches']} errorHandling={stats['errorHandling']}"
            )
        for w in warns:
            print(f"       WARN: {w}")
        for e in errs:
            print(f"       ERROR: {e}")
            failed = True
    print()
    if failed:
        print("Validation FAILED.")
        return 1
    print("All n8n workflows passed schema, zero-credential, and rule checks.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
