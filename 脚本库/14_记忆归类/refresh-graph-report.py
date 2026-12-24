# refresh-graph-report.py —— 根据现有 graph.json 生成 GRAPH_REPORT.md / 标签 / 分析侧车
# 用法：
#   python refresh-graph-report.py <graph.json> <root> <report.md> <labels.json> [cost.json ...]
# 说明：不重聚类、不改 graph.json；用于 update-graph.ps1 合并图后的报告收尾。
import json
import sys
from pathlib import Path

from networkx.readwrite import json_graph
from graphify.cluster import score_all
from graphify.analyze import god_nodes, surprising_connections, suggest_questions
from graphify.report import generate


def main(graph_path, root, report_path, labels_path, *cost_paths):
    graph_path = Path(graph_path)
    data = json.loads(graph_path.read_text(encoding="utf-8"))
    if "links" not in data and "edges" in data:
        data = dict(data, links=data["edges"])
    G = json_graph.node_link_graph(data, edges="links")

    token_cost = {"input": 0, "output": 0}
    for cp in cost_paths:
        p = Path(cp)
        if p.exists():
            d = json.loads(p.read_text(encoding="utf-8"))
            token_cost["input"] += int(d.get("total_input_tokens", 0))
            token_cost["output"] += int(d.get("total_output_tokens", 0))

    communities = {}
    labels = {}
    for nid, attrs in G.nodes(data=True):
        c = attrs.get("community")
        if c is None:
            continue
        c = int(c)
        communities.setdefault(c, []).append(nid)
        name = attrs.get("community_name")
        if name and c not in labels:
            labels[c] = name
    for c in communities:
        labels.setdefault(c, f"Community {c}")

    cohesion = score_all(G, communities)
    gods = god_nodes(G)
    surprises = surprising_connections(G, communities)
    questions = suggest_questions(G, communities, labels)
    source_files = {
        n.get("source_file") for n in data.get("nodes", [])
        if isinstance(n, dict) and n.get("source_file")
    }
    detection = {"total_files": len(source_files), "total_words": 0, "files": {}}
    report = generate(
        G, communities, cohesion, labels, gods, surprises,
        detection, token_cost, str(root),
        suggested_questions=questions,
    )
    Path(report_path).write_text(report, encoding="utf-8", newline="\n")
    Path(labels_path).write_text(
        json.dumps({str(k): v for k, v in labels.items()}, ensure_ascii=False, indent=2),
        encoding="utf-8", newline="\n",
    )
    analysis = {
        "communities": {str(k): v for k, v in communities.items()},
        "cohesion": {str(k): v for k, v in cohesion.items()},
        "gods": gods,
        "surprises": surprises,
        "questions": questions,
    }
    analysis_path = Path(report_path).with_name(".graphify_analysis.json")
    analysis_path.write_text(
        json.dumps(analysis, indent=2, ensure_ascii=False),
        encoding="utf-8", newline="\n",
    )
    print(f"{graph_path}: {G.number_of_nodes()} nodes, {G.number_of_edges()} edges, {len(communities)} communities")


if __name__ == "__main__":
    main(*sys.argv[1:])
