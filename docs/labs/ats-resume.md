# Resume & ATS Lab

!!! abstract "Goal"
    Get past the **Applicant Tracking System** (the software that parses, scores and filters resumes before a human reads them) by tailoring your resume to each job description, and measure it instead of guessing.

The ATS background this lab builds on was contributed to the original plan by [Alex Philip](https://github.com/alexphilipjames).

**Time:** 1–2 hours per target role · **Where:** toolbox (or any Python 3) · **Files:** [`labs/ats/`](https://github.com/olg200492/devops-interview-prep/tree/main/labs/ats)

## How an ATS treats your resume

1. **Parses** the file into text and fields (name, contact, titles, dates, skills). Tables, columns, text boxes, headers/footers and images often come out scrambled or empty.
2. **Matches** it against the job description: keywords, job titles, years of experience.
3. **Ranks/filters**: recruiters search and sort candidates by score or keyword (e.g. *"Terraform AND Kubernetes"*).

Recruiters then spend about 6–8 seconds on each resume that makes it through, so after the ATS it still has to read quickly for a human.

---

## Exercise 1 · Run the keyword checker on the sample

```bash
cd /labs/ats      # inside the toolbox (or any machine with python3)
python3 ats_check.py sample/resume.txt sample/job-description.txt
```

- [ ] Read the output: coverage %, missing keywords, structure warnings.
- [ ] Edit `sample/resume.txt` and add the missing keywords **that would be true** (e.g. a GitHub Actions bullet). Re-run until it's above 80%.

??? success "`ats_check.py`"
    ```python
    --8<-- "labs/ats/ats_check.py"
    ```

## Exercise 2 · Your resume vs a real job description

- [ ] Save a real JD you're targeting as `jd.txt` (copy-paste the text).
- [ ] Export your resume as `.docx` or `.txt` and run the checker.
- [ ] **Parse test:** copy-paste all the text out of your PDF into a plain text editor. If sections come out in the wrong order or text is missing, an ATS will see the same thing. Switch to a single-column layout.

```bash
python3 ats_check.py my-resume.docx jd.txt
```

!!! warning "Keywords must be true"
    Don't stuff keywords you can't back up. Every keyword is a topic you can be asked about in the interview. If a missing keyword is something you could learn, do the matching lab on this site first, then write about what you built.

## Exercise 3 · Rewrite bullets with impact

**Formula:** *Action verb* + *what you built/changed* + *tool/keyword* + *measurable result*.

| ❌ Before | ✅ After |
|---|---|
| Responsible for CI/CD pipelines | Built **GitHub Actions** CI/CD for 12 services with automated tests and image scanning, cutting deploy time from **2 h to 15 min** |
| Worked with Kubernetes | Migrated 25 services to **Kubernetes (EKS)** with Helm and HPA, reducing infra cost **30%** |
| Did monitoring | Introduced **Prometheus/Grafana** SLO alerting, reducing MTTR **40%** and pages per week from 30 to 6 |
| Wrote Terraform | Authored versioned **Terraform** modules (VPC, RDS, EKS) adopted by 6 teams, with remote state and policy checks in CI |

- [ ] Rewrite 5 of your own bullets with this formula. Every bullet should have a number.
- [ ] Turn these labs into resume projects, e.g. *"Built a GitOps-style CI/CD pipeline (GitHub Actions, kind, Trivy/Grype, GHCR) with blue/green and canary deploys"*.

## ATS-friendly formatting checklist

- [ ] Single column; no tables, text boxes, graphics, icons or skill bars
- [ ] Standard headings: **Summary, Experience, Skills, Projects, Education, Certifications**
- [ ] Contact info in the body, not in the header/footer
- [ ] Standard fonts (Arial, Calibri, Times New Roman), 10–12 pt
- [ ] `.docx` or text-based PDF (not a scanned image), unless the posting asks for something else
- [ ] Job title at the top matches the posting (e.g. *DevOps Engineer*)
- [ ] Both spellings of acronyms once: "Infrastructure as Code (IaC)", "Continuous Integration/Continuous Delivery (CI/CD)"
- [ ] Dates in a consistent format (`2022 – present`)
- [ ] Links: GitHub (pin repos that show these labs), LinkedIn, portfolio

## What to include in a DevOps resume

| Section | Content |
|---|---|
| **Title** | The job title you're applying for |
| **Summary** | 2–3 lines: years, focus areas, strongest platforms, what you want next |
| **Skills** | Grouped: *Cloud · Containers & Orchestration · IaC & Config · CI/CD · Observability · Languages · Security* |
| **Experience** | 3–6 impact bullets per role, newest first, focused on what you *built, automated, optimized or secured* |
| **Projects** | Especially if you're switching into DevOps: link to repos (e.g. your fork of this lab site) |
| **Certifications** | CKA/CKAD, AWS DevOps Pro / SA, Azure AZ-400, Terraform Associate |

## Helpful tools

1. [Resumake](https://resumake.io/): free, simple resume builder
2. [Standard Resume](https://standardresume.co/): clean ATS-friendly templates
3. [Jobscan](https://www.jobscan.co/): compares your resume to a JD (a commercial version of Exercise 1)
4. [Novoresume](https://novoresume.com/): ATS-friendly templates with tips
5. [Zety](https://zety.com/resume-builder): guided builder
6. [Microsoft ATS templates](https://create.microsoft.com/en-us/templates/ats-resumes): ATS-friendly Word templates

!!! success "Final thought"
    Getting past the ATS is the **first gate**. Treat it like a technical challenge: measure, iterate, ship. After that, your skills and the work you've done in these labs speak for themselves.
