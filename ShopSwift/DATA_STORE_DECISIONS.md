# ShopSwift — Choosing the Right Data Store

The whole ShopSwift build comes down to one repeated decision: **for this
particular data, do I want flexibility or do I want guarantees?** You can't
maximise both at once, so AWS gives you different services tuned to each end of
that trade-off. This is the reasoning, distilled.

---

## The five stores and why each was chosen

| Data | Service | Type | The deciding property |
|------|---------|------|-----------------------|
| Product images & media | **S3** | Object | Durable, cheap, URL-addressable; lifecycle tiering to Glacier |
| OS, logs, swap | **EBS** | Block | A fast local disk for ONE instance in ONE AZ |
| Shared docs & config | **EFS** | File (NFS) | The SAME files mounted by MANY instances across AZs |
| Live carts & sessions | **DynamoDB** | NoSQL | Flexible shape + auto-scale + single-digit-ms reads |
| Checkout & orders | **RDS (PostgreSQL)** | Relational | Strict schema + enforced relationships + ACID |

---

## Storage: object vs block vs file

These three are not interchangeable; they're different *shapes* of storage.

- **S3 (object).** You PUT and GET whole objects by key over HTTP. No filesystem,
  no mounting. Infinitely scalable, 11 nines durable. Perfect for media, backups,
  static assets. Wrong for an OS or a database (you can't "run" from it).

- **EBS (block).** A raw virtual disk. The OS puts a filesystem on it and
  reads/writes blocks. Fast, low-latency — but bound to **one instance in one
  AZ**. You felt this twice: the volume had to be created in the instance's AZ,
  and it could only attach to that one box.

- **EFS (file).** A shared filesystem you mount over the network (NFS). **Many
  instances, many AZs, same files, simultaneously.** This is the capability EBS
  structurally lacks — proven by writing on instance A and reading on instance B
  in a different AZ.

Quick test: *one machine's disk?* → EBS. *Many machines sharing files?* → EFS.
*Blobs fetched by URL?* → S3.

---

## Databases: the SQL vs NoSQL decision

This is the heart of Part 2. Ask one question:

> **Does this data have strict relationships and need transaction guarantees?**

### YES → Relational / SQL (RDS / Aurora)
Use when correctness is non-negotiable: payments, orders, inventory, anything
involving money or referential integrity.

- **Strict schema** — every column defined up front, types enforced.
- **Relationships enforced** — a foreign key means an order literally cannot
  reference a user who doesn't exist. (Demonstrated: PostgreSQL rejected
  `user_id = 999`.)
- **ACID transactions** — a multi-step operation (charge card, decrement stock,
  write order) either fully completes or fully rolls back. No half-states.
- **CHECK constraints** — business rules like "qty > 0" enforced at the data
  layer. (Demonstrated: PostgreSQL rejected `qty = 0`.)

The cost of these guarantees is rigidity and harder horizontal scaling.

### NO → NoSQL (DynamoDB)
Use when speed, flexibility, and effortless scale matter more than relational
integrity: carts, sessions, user preferences, event logs, high-velocity web data.

- **Flexible schema** — declare only key attributes; every item can differ.
  (Demonstrated: one cart had `size` + `expires_at`, another had `promo_code`,
  in the same table, no migration.)
- **Single-digit-ms latency at any scale** — reads by partition key are near
  instant whether it's a quiet Tuesday or Black Friday.
- **Auto-scaling** — `PAY_PER_REQUEST` absorbs traffic spikes with zero capacity
  planning.
- **TTL** — items (e.g. sessions) auto-expire and delete themselves.

The cost of this flexibility is no joins, no foreign keys, no cross-item
transactions in the relational sense — the database won't protect relationships
for you, because it doesn't know they exist.

---

## The one-line mental model

> **Flexibility vs Guarantees.** Carts want flexibility → DynamoDB.
> Orders want guarantees → RDS. The same platform runs both, on purpose.

The mistake to avoid is forcing all data into one store. ShopSwift uses five
different stores because it has five different data shapes — and matching the
store to the shape is the actual skill.

---

## Exam quick-fire (AWS Cloud Practitioner)

- **S3** = object storage, 11 nines durability, lifecycle → Glacier.
- **EBS** = block storage, single AZ, single instance, for EC2 volumes.
- **EFS** = managed NFS file storage, multi-AZ, many instances (Linux).
- **RDS** = managed relational DB (Postgres/MySQL/etc.); **Aurora** = AWS-native,
  up to 5x MySQL / 3x PostgreSQL throughput.
- **DynamoDB** = managed NoSQL key-value/document, single-digit-ms, serverless
  scaling, TTL.
- **Secrets Manager** = stores/rotates credentials; `manage_master_user_password`
  keeps the RDS password out of code and state entirely.
