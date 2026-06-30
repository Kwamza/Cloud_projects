Terraform Cloud Projects

A collection of hands-on infrastructure-as-code projects built with Terraform on AWS to solve real-world business scenarios. Each project lives in its own folder, models a specific use case (e.g. a scalable web app, a secure data pipeline, a multi-environment setup), and is meant to be deployed, tested, and torn down independently.

The goal of this repo isn't just to write Terraform that works — it's to practice thinking like a cloud engineer: translating a business requirement into an architecture, then into reusable, modular, well-documented code.

Why this repo exists


Build muscle memory with Terraform syntax, state management, and module design
Practice mapping business problems ("we need to cut hosting costs," "we need a fault-tolerant API") to concrete cloud architectures
Get comfortable with multi-environment workflows (dev/staging/prod) and remote state
Build a portfolio of deployable, reviewable infrastructure code


Repo structure

.
├── projects/
│   ├── 01-static-site-hosting/
│   ├── 02-three-tier-web-app/
│   ├── 03-serverless-api/
│   ├── 04-vpc-network-design/
│   └── ...
├── modules/
│   ├── networking/
│   ├── compute/
│   └── ...
├── docs/
│   └── architecture-diagrams/
└── README.md

Each project folder is self-contained and includes:


main.tf, variables.tf, outputs.tf — core Terraform configuration
terraform.tfvars.example — sample variables to copy and customize
README.md — the business scenario, architecture decisions, and how to deploy/destroy
(where relevant) an architecture diagram


Shared, reusable components live in modules/ and are referenced by multiple projects.

Project format

Every project README follows the same template so the scenario and reasoning are easy to scan:


Business scenario — the problem being solved and any constraints (budget, compliance, scale)
Architecture — diagram and explanation of the chosen resources
Terraform design decisions — why this module structure, state backend, naming convention, etc.
How to deploy
How to destroy / clean up
Lessons learned
