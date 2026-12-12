<div align="center">

# Containerized Web Application Deployment on AWS
### with Load Balancing, Auto Scaling & Monitoring

![AWS](https://img.shields.io/badge/AWS-Cloud-232F3E?style=for-the-badge&logo=amazonaws&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-Containers-2496ED?style=for-the-badge&logo=docker&logoColor=white)
![Nginx](https://img.shields.io/badge/Nginx-1.27--alpine-009639?style=for-the-badge&logo=nginx&logoColor=white)
![Region](https://img.shields.io/badge/Region-ap--southeast--2-orange?style=for-the-badge)
![Status](https://img.shields.io/badge/Resources-Cleaned%20Up-success?style=for-the-badge)

A static website packaged as a Docker image and deployed on AWS behind an **Application Load Balancer**, with an **Auto Scaling Group** for self-healing and CPU-based scaling, and **CloudWatch + SNS** for email alerts. Built by hand in the AWS Console, tested, documented with screenshots, and then fully cleaned up to avoid charges.

**Author:** Nilesh Indradev Yadav &nbsp;|&nbsp; [LinkedIn](https://www.linkedin.com/in/nilesh-yadav-922951349) &nbsp;|&nbsp; [GitHub](https://github.com/nileshyadav2803)
**Docker image:** `nileshyadavny/portfolio:v1` (Docker Hub, public)

</div>

---

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [Verified Results](#2-verified-results)
3. [Architecture](#3-architecture)
4. [Technology Stack](#4-technology-stack)
5. [Network and Security Design](#5-network-and-security-design)
6. [Implementation, Step by Step](#6-implementation-step-by-step)
7. [Testing and Validation](#7-testing-and-validation)
8. [Monitoring and Alerting](#8-monitoring-and-alerting)
9. [Problems Faced and How I Fixed Them](#9-problems-faced-and-how-i-fixed-them)
10. [Cost Optimization and Cleanup](#10-cost-optimization-and-cleanup)
11. [Design Decisions](#11-design-decisions)
12. [Limitations and Possible Improvements](#12-limitations-and-possible-improvements)
13. [What I Learned](#13-what-i-learned)
14. [Repository Structure](#14-repository-structure)

---

## 1. Project Overview

### Objective
Deploy a containerized web application on AWS the way a small production setup is built: a single public entry point, servers that cannot be reached directly, automatic replacement of failed servers, automatic scaling under load, alerts by email, backups, and strict cost control.

### What was built
- A static website (HTML and CSS only) packaged in a Docker image based on `nginx:1.27-alpine`, published to Docker Hub with a fixed version tag (`v1`, not `latest`).
- A custom VPC with two public subnets in two Availability Zones.
- An Application Load Balancer that forwards traffic to a Target Group.
- An Auto Scaling Group (min 1, desired 1, max 2) that launches EC2 instances from a Launch Template. Each new instance installs Docker and starts the container by itself through user data.
- CloudWatch alarms and an SNS topic that send email alerts.
- A private, encrypted S3 bucket for backups, accessed from EC2 through an IAM role (no access keys on the server).
- An EBS snapshot as a disk-level backup.

### Scope
This is a learning and portfolio project. It intentionally uses only core AWS services that I can explain end to end.

---

## 2. Verified Results

Every row below is backed by a screenshot in this repository.

| Capability | What happened | Proof |
|---|---|---|
| **Container deployment** | Image pulled from Docker Hub and served on port 80 | Screenshots 12, 13 |
| **Single entry point** | Website opens through the ALB DNS name; servers only accept web traffic from the ALB | Screenshots 24, 27 |
| **Self-healing** | An instance was terminated manually, the ASG launched a replacement, and the same ALB DNS name served the site again | Screenshots 28 to 32 |
| **Alerting** | CPU stress moved the CloudWatch alarm to *In alarm* and an email arrived through SNS | Screenshots 33, 34 |
| **Scale-out** | Under CPU load, the target tracking policy launched a second instance | Screenshots 35 to 38 |
| **Scale-in** | After the load stopped, the group terminated the extra instance and returned to one | Screenshot 39 |
| **Cost control** | Billing page showed *Total amount due: $0.00*; all resources deleted after testing | Screenshots 40, 41 |

---

## 3. Architecture

```mermaid
flowchart LR
    U["User / Browser"] -->|"HTTP 80"| ALB["Application Load Balancer<br/>(alb-sg)"]

    subgraph VPC["VPC 10.0.0.0/16 - ap-southeast-2 (Sydney)"]
        IGW["Internet Gateway"]
        subgraph AZ1["Availability Zone 2a - public-subnet-1"]
            EC2A["EC2 t3.micro<br/>Docker: nginx container<br/>(web-sg)"]
        end
        subgraph AZ2["Availability Zone 2b - public-subnet-2"]
            EC2B["EC2 (added on scale-out)<br/>Docker: nginx container<br/>(web-sg)"]
        end
        TG["Target Group<br/>health check: /"]
        ASG["Auto Scaling Group<br/>min 1 / desired 1 / max 2<br/>target tracking: CPU 50%"]
    end

    U --> IGW --> ALB
    ALB --> TG
    TG --> EC2A
    TG --> EC2B
    ASG -. "launches / replaces" .-> EC2A
    ASG -. "launches / replaces" .-> EC2B

    EC2A -. "CPU metric" .-> CW["CloudWatch Alarm<br/>CPU > 50%"]
    CW --> SNS["SNS Topic"] --> MAIL["Email alert"]
    ASG -. "launch / terminate notifications" .-> SNS

    EC2A -. "IAM role: s3 upload only" .-> S3["Private S3 bucket<br/>backups, 30-day lifecycle"]
    DH["Docker Hub<br/>nileshyadavny/portfolio:v1"] -. "docker pull via user data" .-> EC2A
```

### Traffic path
`User > Internet Gateway > Application Load Balancer > Target Group > EC2 instance > Docker container (nginx, port 80)`

### Scaling and self-healing logic
```mermaid
flowchart TD
    A["Instance terminated or unhealthy"] --> B["ASG health check (EC2 + ELB)"]
    B --> C["ASG launches replacement from Launch Template"]
    C --> D["User data installs Docker and runs the container"]
    D --> E["Target Group health check passes on /"]
    E --> F["ALB sends traffic to the new instance"]

    G["Average CPU above 50%"] --> H["Target tracking policy"]
    H --> I["ASG adds an instance (max 2)"]
    J["CPU drops back"] --> K["Policy scales in"]
    K --> L["ASG removes the extra instance (min 1)"]
```

---

## 4. Technology Stack

| Area | Tools and services |
|---|---|
| Containers | Docker, Docker Hub, Nginx (`nginx:1.27-alpine`) |
| Compute | Amazon EC2 (`t3.micro`, Amazon Linux 2023), Launch Template, Auto Scaling Group |
| Networking | VPC, public subnets, Internet Gateway, Route Table, Security Groups |
| Load balancing | Application Load Balancer, Target Group |
| Storage and backup | EBS (8 GiB gp3), EBS snapshot, S3 |
| Monitoring and alerts | CloudWatch alarms, SNS |
| Access control | IAM user with MFA, IAM role and policy for EC2 |
| Tools used | VS Code, Docker Desktop, MobaXterm (SSH), AWS Console |

---

## 5. Network and Security Design

### Network layout

| Resource | Value |
|---|---|
| Region | Sydney (`ap-southeast-2`) |
| VPC | `portfolio-vpc`, `10.0.0.0/16` |
| Subnet 1 | `public-subnet-1`, `10.0.1.0/24`, AZ `ap-southeast-2a` |
| Subnet 2 | `public-subnet-2`, `10.0.2.0/24`, AZ `ap-southeast-2b` |
| Internet Gateway | `portfolio-igw` |
| Route table | `public-rt`: `0.0.0.0/0` to the Internet Gateway, associated with both subnets |

### Security Groups (layered access)

| Security Group | Inbound rule | Source | Why |
|---|---|---|---|
| `alb-sg` | HTTP 80 | My IP only (during testing) | Only I could open the load balancer while testing |
| `web-sg` | HTTP 80 | `alb-sg` (security group reference) | Servers accept web traffic **only from the load balancer**, never directly |
| `web-sg` | SSH 22 | My IP only | Administration access limited to one address |

### Other security measures
- IAM login uses an IAM user with **MFA** enabled.
- EC2 gets S3 access through an **IAM role**, so no access keys are stored on the server. The policy allows only `PutObject` and `ListBucket` on one bucket.
- The S3 bucket has **Block Public Access** on and **encryption** (SSE-S3) enabled.
- No secrets are stored in the Docker image.
- The SSH key pair is kept on my laptop only and is **not** part of this repository.

---

## 6. Implementation, Step by Step

> **Why this order?** Each step depends on the previous one: the network must exist before servers, a server must work by hand before it is turned into a template, and the template must exist before an Auto Scaling Group can use it. The Auto Scaling Group and load balancer were built last, so every earlier piece had already been tested.

### Step 1: Cost safety first
**What:** Created a Zero-Spend budget ($1.00) with an email alert at actual cost above $0.01.
**Why:** Cloud resources bill by the hour. An alert before any resource exists protects against forgotten resources.

![Budget](screenshots/01-budget.png)
![Budget alert](screenshots/02-budget-alert.png)

### Step 2: Website and Docker image
**What:** Built a static HTML and CSS website, wrote a Dockerfile (`nginx:1.27-alpine`, port 80), tested it locally in Docker Desktop, and pushed it to Docker Hub as `nileshyadavny/portfolio:v1`.
**Why:** Packaging once means every EC2 instance runs exactly the same thing. A fixed tag (`v1`) is used instead of `latest` so the deployed version is always known.

### Step 3: VPC and networking
**What:** Created `portfolio-vpc` (`10.0.0.0/16`), two public subnets in two Availability Zones, attached an Internet Gateway, and created a route table sending `0.0.0.0/0` to the gateway. Enabled auto-assign public IPv4 on both subnets.
**Why:** A custom VPC gives full control over addressing and traffic. Two subnets in two AZs are required by the load balancer and allow the Auto Scaling Group to spread instances.

![VPC](screenshots/03-portfolio-vpc.png)
![Subnets](screenshots/04-subnets.png)
![Internet Gateway](screenshots/05-portfolio-igw.png)
![Route table](screenshots/06-route-table.png)
![Subnet association](screenshots/07-subnet-association.png)

### Step 4: Security Group for the web server
**What:** Created `web-sg` in `portfolio-vpc` with HTTP 80 and SSH 22, both restricted to my IP at first.
**Why:** Security Groups work as a stateful firewall at instance level. Starting restrictive and opening only what is needed is safer than the reverse.

![web-sg](screenshots/08-web-sg.png)

### Step 5: First EC2 server, Docker and the website (manual build)
**What:** Launched an Amazon Linux 2023 `t3.micro` (8 GiB gp3) in `public-subnet-1`, connected over SSH, installed Docker, pulled the image and started the container.

```bash
sudo dnf install -y docker                 # install Docker engine
sudo systemctl enable --now docker         # start Docker now and on every boot
sudo docker run -d -p 80:80 --restart always --name portfolio nileshyadavny/portfolio:v1
```

| Part of the command | Meaning |
|---|---|
| `-d` | Run the container in the background |
| `-p 80:80` | Map port 80 of the server to port 80 of the container |
| `--restart always` | Restart the container automatically after a crash or reboot |
| `--name portfolio` | Fixed container name |

**Why manual first:** The exact commands had to work by hand before they could be automated in a Launch Template.

![EC2 running](screenshots/09-ec2-running.png)
![SSH connected](screenshots/10-ssh-connected.png)
![Docker installed](screenshots/11-docker-installed.png)
![Image pull](screenshots/12-docker-image-pull-from-ec2.png)
![Website running](screenshots/13-website-running.png)

### Step 6: Backup and alerting
**What:** Took an EBS snapshot of the server disk, created an SNS topic (`portfolio-alerts`) with a confirmed email subscription, and created a CloudWatch CPU alarm.
**Why:** The snapshot protects the disk contents. SNS is the delivery channel that alarms and Auto Scaling use to send email.

![EBS snapshot](screenshots/14-ebs-snapshot.png)
![SNS subscription mail](screenshots/15-a-subscription-mail.png)
![SNS subscription confirmed](screenshots/15-b-sns-subscription-confirmed.png)
![CloudWatch alarm](screenshots/16-cloudwatch-alarm.png)

### Step 7: Private S3 backup bucket with IAM role
**What:** Created a private bucket with Block Public Access on, SSE-S3 encryption, and a lifecycle rule that deletes backups after 30 days. Created an IAM policy (`PutObject` and `ListBucket` on that bucket only), attached it to a role, and attached the role to the EC2 instance. Archived the website files from the container and uploaded them with the AWS CLI.
**Why:** S3 is cheap durable storage for backups. The IAM role gives the server temporary credentials automatically, so no access key ever sits on the machine. The lifecycle rule keeps storage from growing forever.

![S3 bucket](screenshots/17-s3-bucket-created.png)
![S3 lifecycle](screenshots/18-s3-lifecycle.png)
![Backup uploaded](screenshots/19-s3-backup-uploaded.png)

### Step 8: Launch Template
**What:** Created `portfolio-lt-v1`: Amazon Linux 2023, `t3.micro`, key pair, `web-sg`, 8 GiB gp3, the IAM role, and user data that installs Docker and runs the container.
**Why:** The Auto Scaling Group needs a fixed recipe to create identical servers with no manual work. Because of user data, every new instance serves the website within minutes of launch.

![Launch template](screenshots/20-launch-template.png)

### Step 9: Application Load Balancer, Target Group and Auto Scaling Group

| Component | Configuration |
|---|---|
| `alb-sg` | HTTP 80 from my IP |
| Target Group `portfolio-tg` | Instance type, HTTP 80, health check path `/` |
| ALB `portfolio-alb` | Internet-facing, both public subnets, `alb-sg`, listener HTTP 80 forwarding to `portfolio-tg` |
| `web-sg` change | HTTP source changed from my IP to `alb-sg` |
| ASG `portfolio-asg` | Launch Template `portfolio-lt-v1`, both subnets, `portfolio-tg`, min 1 / desired 1 / max 2, health checks **EC2 + ELB**, grace period 300 s, notifications to `portfolio-alerts` |

**Why:** The ALB gives one stable entry point (the DNS name) while servers behind it can change. Changing `web-sg` to accept HTTP only from `alb-sg` means nobody can reach a server directly. ELB health checks let the ASG replace an instance whose website is down, not only one that is powered off.

![ALB security group](screenshots/21-alb-sg.png)
![Target group](screenshots/22-target-group.png)
![Load balancer](screenshots/23-load-balancer.png)
![web-sg inbound rules](screenshots/24-web-sg-inbound.png)
![Auto Scaling Group](screenshots/25-Auto-scaling-group.png)
![Target healthy](screenshots/26-target-group-healthy.png)
![Website via ALB DNS](screenshots/27-website-via-alb-dns.png)

---

## 7. Testing and Validation

### Test 1: Self-healing (terminate test)
**Method:** Terminated one instance of the Auto Scaling Group from the console.
**Result:** The ASG launched a replacement automatically, the new instance became healthy in the Target Group, and the website opened again on the **same ALB DNS name**. SNS sent terminate and launch emails.

![Terminate and launch](screenshots/28-ASG-terminate-launch.png)
![Website after terminate](screenshots/29-website-after-terminate.png)
![New instance launched by ASG](screenshots/30-new-instance-launch-via-ASG-after-one-terminated.png)
![Email: terminate](screenshots/31-email-ASG-terminate.png)
![Email: launch](screenshots/32-email-ASG-launch.png)

### Test 2: CPU stress test and alarm
**Method:** Logged in to an ASG instance over SSH and ran:

```bash
for i in 1 2; do (timeout 600 sh -c 'while :; do :; done' &) ; done
top
```

| Part | Meaning |
|---|---|
| `while :; do :; done` | An infinite loop that does nothing but keep one CPU core busy |
| `for i in 1 2` | Start two loops because a `t3.micro` has 2 vCPUs, so both cores are loaded |
| `timeout 600` | Stop each loop automatically after 600 seconds so the load never runs forever |
| `&` and the `( ... )` | Run in the background so the terminal stays usable |
| `top` | Check live CPU usage; the `us` (user) value reached about 100% |
| `pkill -f "while :"` | Stop the loops early if needed |

**Result:** The alarm moved to **In alarm** and an email arrived through SNS.

![Alarm in alarm state](screenshots/33-alarm-in-state.png)
![Alarm email](screenshots/34-email-alarm.png)

### Test 3: Scale-out and scale-in
**Method:** Added a target tracking scaling policy (`portfolio-cpu-target-50`, average CPU 50%, scale-in enabled) and repeated the stress test (this time with `timeout 1200`).
**Result:** The Auto Scaling Group launched a second instance (activity status showed *Waiting for instance warmup*, and an SNS email confirmed the launch). After the stress ended and CPU dropped, the group terminated the extra instance and went back to one.

![Scaling policy](screenshots/35-scaling-policy.png)
![Scale-out activity](screenshots/36-ASG-scale-out-activity.png)
![Two instances running](screenshots/37-ASG-Two-instances-running.png)
![Scale-out email](screenshots/38-ASG-Email-scale-out.png)
![Scale-in activity](screenshots/39-ASG-scale-in-activity.png)

---

## 8. Monitoring and Alerting

| Item | Configuration |
|---|---|
| Alarm (final) | `portfolio-asg-cpu-high` on **EC2 > By Auto Scaling Group > CPUUtilization**, statistic Average, period 5 minutes, static threshold greater than 50, action: notify SNS topic `portfolio-alerts` |
| Scaling policy | Target tracking, average CPU 50%, default instance warmup |
| SNS topic | `portfolio-alerts` (Standard) with a confirmed email subscription |
| ASG notifications | Launch and terminate events sent to the same topic |

**Alarm vs scaling policy:** An alarm only *notifies* (here, by email). A scaling policy *acts* (adds or removes servers). In this project the alarm is for human awareness and the target tracking policy does the scaling.

**Why the alarm is on the Auto Scaling Group level:** The first alarm watched one specific instance ID. Instances in an ASG are replaced over time, so that alarm never reacted to the stress on the new server. An ASG-level metric follows the group no matter which instances are running.

**Target tracking:** Instead of writing separate scale-out and scale-in rules, I set a target (average CPU 50%) and the service keeps the group close to it.

**Instance warmup:** The time a new instance needs before its metrics count. It prevents the policy from over-reacting while a new server is still starting.

---

## 9. Problems Faced and How I Fixed Them

| # | Problem | Cause | Fix |
|---|---|---|---|
| 1 | First `web-sg` was created in the wrong VPC | Default VPC was selected | Deleted it and created it in `portfolio-vpc` |
| 2 | Website and SSH timed out after some time | My public IP had changed; the security group still had the old one | Re-selected "My IP" in the rule |
| 3 | `You may not specify a referenced group id for an existing IPv4 CIDR rule` | Tried to turn an existing CIDR rule into a security-group source | Deleted the old rule and added a new one with `alb-sg` as the source |
| 4 | ASG launch failed: `No Ipv6 CIDR associated to subnet ... resource-name-dns-a-a-a-a-record` | Launch Template v1 had the IPv6 DNS (AAAA) option on, but the subnets have no IPv6 CIDR | Created Launch Template **version 2** with the option off and set it as default; the ASG retried and launched |
| 5 | Mistook launch and terminate notifications for failures | Activity notifications are sent for successful events too | Checked **Activity history** for the real *Failed* rows |
| 6 | Alarm did not trigger during the first stress test | It watched the old standalone instance ID, not the ASG instance | Created a new alarm on the ASG-level CPU metric |

---

## 10. Cost Optimization and Cleanup

### Cost-aware choices
- Free-tier friendly size: `t3.micro` with a small 8 GiB gp3 disk.
- **No NAT Gateway** (it bills hourly); servers sit in public subnets protected by Security Group rules.
- Auto Scaling capped at **2** instances.
- S3 lifecycle rule deletes old backups after 30 days.
- Budget alert set before building anything.
- Resources were deleted as soon as testing was complete.

### Result
At the end of the project the Billing page showed **Total amount due: $0.00** and the budget showed actual spend of $0.00.

![Budget actual spend](screenshots/40-budget-actual-spend.png)
![Bills page](screenshots/41-bills-amount-due.png)

### Cleanup order (and why)

| Order | Resource | Reason for this position |
|---|---|---|
| 1 | Auto Scaling Group | First, otherwise it keeps launching replacement servers; deleting it also terminates its instances |
| 2 | Load Balancer, then Target Group | A Target Group cannot be deleted while a load balancer uses it |
| 3 | Standalone EC2 instance, EBS snapshot, leftover volumes, Elastic IPs | Stop all compute and storage charges |
| 4 | Security Groups: `web-sg`, then `alb-sg` | `web-sg` references `alb-sg`, so `alb-sg` cannot be deleted first |
| 5 | CloudWatch alarms | Nothing left to monitor |
| 6 | S3 bucket (emptied first), Launch Template, SNS topic | Remaining standalone resources |
| 7 | IAM role, then IAM policy | A policy attached to a role cannot be deleted before the role |
| 8 | VPC (with subnets, route table, Internet Gateway) | Last, because everything above lived inside it |

Kept on purpose: the budget alert, the IAM login user with MFA, the Docker Hub image, and this repository.

> **Note:** Always delete resources after practicing to avoid unexpected charges.

---

## 11. Design Decisions

| Decision | Reason |
|---|---|
| Docker image with fixed tag `v1` | Reproducible deployments; `latest` can change without notice |
| Launch Template with user data | New instances configure themselves, which is what makes auto-healing and scaling useful |
| `web-sg` allows HTTP only from `alb-sg` | Servers cannot be reached directly; one controlled entry point |
| Two public subnets in two AZs | Required by the ALB; lets the ASG spread instances across zones |
| ELB + EC2 health checks on the ASG | Replaces a server whose application is unhealthy, not just one that has stopped |
| ASG-level alarm | The set of instances changes over time |
| Target tracking instead of manual step rules | Simpler and keeps CPU near a target |
| No NAT Gateway | Avoids a continuous hourly cost in a learning project |
| S3 used only for backups, accessed via IAM role | Keeps scope small and avoids storing credentials on the server |

---

## 12. Limitations and Possible Improvements

**Current limitations**
- HTTP only (no HTTPS, no custom domain).
- The ALB was restricted to my IP while testing, so it was not open to the public.
- Instances run in public subnets.
- Capacity range is 1 to 2 instances; this is a learning setup, not a production capacity plan.
- The image was built and pushed manually (no CI/CD).
- The S3 bucket is used only for backups; no versioning or replication was configured.

**Possible next steps (not implemented)**
- HTTPS with AWS Certificate Manager and a custom domain with Route 53.
- Private subnets for servers, with the ALB as the only public component.
- Infrastructure as Code (Terraform or CloudFormation).
- CI/CD pipeline to build and push images automatically.
- Container orchestration with ECS.

---

## 13. What I Learned

- How a request travels from the internet to a container, and which component controls each hop.
- Why security groups should reference other security groups instead of IP ranges.
- Why Auto Scaling needs a Launch Template, and why user data makes servers disposable.
- The difference between an alarm (notify) and a scaling policy (act), and why metrics must follow the group rather than a single instance.
- How to read Activity history, health checks and error messages to find the real cause of a failure.
- Why cleanup order matters when resources depend on each other.

---

## 14. Repository Structure

```
.
├── index.html        # website page
├── style.css         # website styles
├── Dockerfile        # nginx:1.27-alpine, serves on port 80
├── images/           # website images
├── screenshots/      # proof screenshots 01 to 41
└── README.md
```

---

<div align="center">

**Nilesh Indradev Yadav** | [LinkedIn](https://www.linkedin.com/in/nilesh-yadav-922951349) | [GitHub](https://github.com/nileshyadav2803)

</div>
