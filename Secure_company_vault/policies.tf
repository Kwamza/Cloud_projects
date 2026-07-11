# ---------- HR ----------
data "aws_iam_policy_document" "hr_access" {
  # Bucket-level action: scope the LIST to the hr-department/ prefix via a condition.
  statement {
    sid       = "AllowListWithinHrPrefix"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.vault.arn]   # <-- bucket ARN, NO path

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["${var.hr_prefix}/", "${var.hr_prefix}/*"]
    }
  }

  # Object-level actions: scope via the resource ARN path.
  statement {
    sid     = "AllowObjectsWithinHrPrefix"
    effect  = "Allow"
    actions = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.vault.arn}/${var.hr_prefix}/*"]  # <-- WITH path
  }
}

resource "aws_iam_group_policy" "hr" {
  name   = "hr-department-access"
  group  = aws_iam_group.hr.name
  policy = data.aws_iam_policy_document.hr_access.json
}

# ---------- Engineering ----------
data "aws_iam_policy_document" "eng_access" {
  statement {
    sid       = "AllowListWithinEngPrefix"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.vault.arn]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["${var.eng_prefix}/", "${var.eng_prefix}/*"]
    }
  }

  statement {
    sid     = "AllowObjectsWithinEngPrefix"
    effect  = "Allow"
    actions = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.vault.arn}/${var.eng_prefix}/*"]
  }
}

resource "aws_iam_group_policy" "eng" {
  name   = "engineering-department-access"
  group  = aws_iam_group.eng.name
  policy = data.aws_iam_policy_document.eng_access.json
}