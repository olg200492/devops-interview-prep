#!/usr/bin/env python3
"""ATS keyword check: how well does a resume match a job description?

Usage:
  python3 ats_check.py RESUME JOB_DESCRIPTION
  python3 ats_check.py sample/resume.txt sample/job-description.txt

RESUME may be .txt, .md or .docx (standard library only, no installs). For a PDF resume,
export it as text first (e.g. `pdftotext resume.pdf`) and check that the text comes out in
reading order. If it doesn't, an ATS will have the same problem.

What it reports (a rough model of what ATS filters do):
  1. keyword coverage: known DevOps tools/concepts in the JD, found / missing in the resume
  2. other frequently repeated JD terms you may want to mirror
  3. structure: standard section headings, contact info, length
"""
import re
import sys
import zipfile
from collections import Counter
from pathlib import Path

# Canonical keyword → regex alternatives (case-insensitive, word-bounded).
KEYWORDS = {
    "AWS": r"aws|amazon web services", "Azure": r"azure", "GCP": r"gcp|google cloud",
    "Kubernetes": r"kubernetes|k8s", "Docker": r"docker", "Helm": r"helm", "EKS": r"eks", "AKS": r"aks", "GKE": r"gke",
    "Terraform": r"terraform", "CloudFormation": r"cloudformation", "Pulumi": r"pulumi",
    "Ansible": r"ansible", "Chef": r"chef", "Puppet": r"puppet", "Packer": r"packer",
    "Jenkins": r"jenkins", "GitHub Actions": r"github actions", "GitLab CI": r"gitlab(?:[ -]ci)?", "Argo CD": r"argo ?cd|argocd",
    "CI/CD": r"ci/cd|ci ?cd|continuous (?:integration|delivery|deployment)",
    "Infrastructure as Code": r"infrastructure as code|iac",
    "Git": r"git", "Linux": r"linux", "Bash": r"bash|shell scripting", "Python": r"python", "Go": r"golang|go",
    "Prometheus": r"prometheus", "Grafana": r"grafana", "ELK": r"elk|elasticsearch|opensearch|kibana|logstash",
    "Datadog": r"datadog", "OpenTelemetry": r"opentelemetry|otel", "Observability": r"observability|monitoring",
    "Vault": r"vault", "IAM": r"iam", "DevSecOps": r"devsecops|security scanning|sast|dast",
    "Networking": r"networking|tcp/ip|dns|load balanc\w+|vpc",
    "Microservices": r"microservices?", "Serverless": r"serverless|lambda",
    "SRE": r"sre|site reliability", "Incident management": r"incident|on-call|postmortem",
    "Agile": r"agile|scrum", "PostgreSQL": r"postgres(?:ql)?", "Redis": r"redis", "Kafka": r"kafka",
}
SECTIONS = ["summary", "experience", "skills", "education", "projects", "certifications"]
STOP = set("""a an and are as at be by for from has have in is it of on or our the to we will with you your
this that who what years year experience work working team teams strong ability across using use including
plus etc role build help new more based within well able job looking join""".split())


def read_text(path: Path) -> str:
    if path.suffix.lower() == ".docx":
        with zipfile.ZipFile(path) as z:
            xml = z.read("word/document.xml").decode("utf8")
        xml = re.sub(r"</w:p>", "\n", xml)
        return re.sub(r"<[^>]+>", "", xml)
    return path.read_text(encoding="utf8", errors="replace")


def find(pattern: str, text: str) -> bool:
    # (?:...) groups the alternation so the boundaries apply to EVERY alternative ("golang|go")
    return re.search(rf"(?<![\w/])(?:{pattern})(?![\w])", text, re.IGNORECASE) is not None


def top_terms(text: str, n=15):
    words = re.findall(r"[a-zA-Z][a-zA-Z+#./-]{2,}", text.lower())
    return [w for w, _ in Counter(w for w in words if w not in STOP).most_common(n)]


def main(resume_path, jd_path):
    resume, jd = read_text(Path(resume_path)), read_text(Path(jd_path))

    wanted = {k: p for k, p in KEYWORDS.items() if find(p, jd)}
    found = sorted(k for k, p in wanted.items() if find(p, resume))
    missing = sorted(set(wanted) - set(found))
    score = round(100 * len(found) / len(wanted)) if wanted else 0

    print(f"\n=== Keyword match: {score}%  ({len(found)}/{len(wanted)} JD keywords found)")
    print("  ✅ found:  ", ", ".join(found) or "-")
    print("  ❌ missing:", ", ".join(missing) or "-")

    extra = [t for t in top_terms(jd) if not find(re.escape(t), resume)]
    print("\n=== Frequent JD terms not in your resume (mirror them if true for you):")
    print("  ", ", ".join(extra[:12]) or "-")

    print("\n=== Structure")
    for s in SECTIONS:
        print(f"  {'✅' if re.search(rf'^\s*{s}\b', resume, re.I | re.M) else '⚠️ '} '{s.title()}' heading")
    print(f"  {'✅' if re.search(r'[\w.+-]+@[\w-]+\.[\w.]+', resume) else '❌'} email address")
    print(f"  {'✅' if re.search(r'linkedin\.com|github\.com', resume, re.I) else '⚠️ '} LinkedIn/GitHub link")
    words = len(resume.split())
    print(f"  {'✅' if 350 <= words <= 900 else '⚠️ '} length: {words} words (aim for ~400-800 for 1-2 pages)")
    metrics = len(re.findall(r"\d+\s?%|\$\s?\d|\d+x\b|\d+\s?(?:ms|min|hours?|servers|services|clusters)", resume, re.I))
    print(f"  {'✅' if metrics >= 4 else '⚠️ '} quantified achievements: {metrics} numbers/percentages found")

    print("\nVerdict:", "strong match 👍" if score >= 80 else "decent: add missing keywords you truly have" if score >= 60
          else "weak: tailor this resume to the JD before applying")
    return 0 if score >= 60 else 1


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    sys.exit(main(*sys.argv[1:]))
