resource "aws_dynamodb_table" "carts" {
  name = "shopswift-carts"

  # On-demand: DynamoDB scales capacity automatically with traffic.
  # This is the whole answer to "scale seamlessly during Black Friday
  # without manual intervention" - no capacity planning, ever.
  billing_mode = "PAY_PER_REQUEST"

  # The partition key - the ONE attribute every item must have.
  hash_key = "user_id"

  # ONLY declare attributes used as keys. Everything else about an
  # item is undeclared and can differ item-to-item. That's the flexible
  # schema - the opposite of RDS where you define every column up front.
  attribute {
    name = "user_id"
    type = "S" # String
  }

  # TTL: sessions auto-expire. DynamoDB deletes items whose 'expires_at'
  # (a Unix timestamp) is in the past - free cleanup, no cron job.
  ttl {
    attribute_name = "expires_at"
    enabled        = true
  }

  # Continuous backups (optional - small ongoing cost, see note)
  point_in_time_recovery {
    enabled = false
  }

  tags = {
    Project = "ShopSwift"
    Tier    = "database"
    Purpose = "live-carts-and-sessions"
  }
}