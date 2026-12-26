# IAM users and policies for gallformers infrastructure.
#
# Users:
#   - litestream-gallformers: the database snapshot workflow's old user, no longer
#     used since the workflow assumes the gallformers-backup role. Name is
#     historical from the SQLite/Litestream era.
#   - s3-upload: Image uploads to S3
#
# Roles:
#   - gallformers-backup: the database snapshot workflow (GitHub Actions), through
#     GitHub's OIDC tokens, with no access key.
#
# The jeff IAM user is a personal admin account and is NOT managed here.
# Access keys are NOT managed by OpenTofu — they stay in secrets management.

# -----------------------------------------------------------------------------
# IAM Users
# -----------------------------------------------------------------------------

resource "aws_iam_user" "litestream_gallformers" {
  name = "litestream-gallformers"

  tags = {
    Project   = var.project
    ManagedBy = "opentofu"
  }

  # The console stores an access key's description as a user tag keyed by the
  # key ID, and keys are rotated by hand, so tags change outside OpenTofu.
  lifecycle {
    ignore_changes = [tags, tags_all]
  }
}

resource "aws_iam_user" "s3_upload" {
  name = "s3-upload"

  tags = {
    Project   = var.project
    ManagedBy = "opentofu"
  }

  # The console stores an access key's description as a user tag keyed by the
  # key ID, and keys are rotated by hand, so tags change outside OpenTofu.
  lifecycle {
    ignore_changes = [tags, tags_all]
  }
}

# -----------------------------------------------------------------------------
# Managed Policies
# -----------------------------------------------------------------------------

resource "aws_iam_policy" "litestream_gallformers_backup" {
  name = "LitestreamGallformersBackup"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "LitestreamBackups"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket",
          "s3:GetBucketLocation",
        ]
        Resource = [
          "arn:aws:s3:::gallformers-backups",
          "arn:aws:s3:::gallformers-backups/*",
          "arn:aws:s3:::gallformers-full-backups",
          "arn:aws:s3:::gallformers-full-backups/*",
        ]
      }
    ]
  })

  tags = {
    Project   = var.project
    ManagedBy = "opentofu"
  }
}

resource "aws_iam_policy" "gallformers_image_upload" {
  name = "GallformersImageUpload"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ImageBucketWrite"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:Put*",
          "s3:DeleteObject",
        ]
        Resource = [
          "${aws_s3_bucket.images.arn}/*",
          "${aws_s3_bucket.private.arn}/*",
        ]
      },
      {
        Sid    = "ImageBucketList"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
        ]
        Resource = [
          aws_s3_bucket.images.arn,
          aws_s3_bucket.private.arn,
        ]
      }
    ]
  })

  tags = {
    Project   = var.project
    ManagedBy = "opentofu"
  }
}

# -----------------------------------------------------------------------------
# GitHub Actions, through OIDC
# -----------------------------------------------------------------------------

# GitHub's identity tokens: a workflow job exchanges one for a role's
# short-lived credentials, so no access key is stored in GitHub. An account
# holds one provider per URL, so another repository's infrastructure that
# needs it looks this one up rather than adding its own.
resource "aws_iam_openid_connect_provider" "github_actions" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]

  tags = {
    Project   = var.project
    ManagedBy = "opentofu"
  }
}

# The database snapshot workflow's role. Only a job in this repository's
# production environment can assume it: GitHub names that environment in the
# token's subject, and only main may use the environment, so no other branch,
# pull request, fork or repository gets in. The subject must stay an exact
# match; a wildcard would let any branch in.
resource "aws_iam_role" "gallformers_backup" {
  name = "gallformers-backup"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Federated = aws_iam_openid_connect_provider.github_actions.arn }
        Action    = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
            "token.actions.githubusercontent.com:sub" = "repo:jeffdc/gallformers:environment:production"
          }
        }
      }
    ]
  })

  tags = {
    Project   = var.project
    ManagedBy = "opentofu"
  }
}

# Upload only: the workflow writes the day's full backup and replaces the
# public snapshot, and needs nothing else. Its credentials can't read, list or
# delete a backup, so they can neither leak the private dumps nor destroy
# them; both buckets are versioned, so an overwrite keeps the earlier version.
resource "aws_iam_policy" "gallformers_backup_upload" {
  name = "GallformersBackupUpload"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "BackupUpload"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:AbortMultipartUpload",
        ]
        Resource = [
          "${aws_s3_bucket.full_backups.arn}/*",
          "${aws_s3_bucket.backups.arn}/public/*",
        ]
      }
    ]
  })

  tags = {
    Project   = var.project
    ManagedBy = "opentofu"
  }
}

# -----------------------------------------------------------------------------
# Policy Attachments
# -----------------------------------------------------------------------------

resource "aws_iam_user_policy_attachment" "litestream_gallformers_backup" {
  user       = aws_iam_user.litestream_gallformers.name
  policy_arn = aws_iam_policy.litestream_gallformers_backup.arn
}

resource "aws_iam_user_policy_attachment" "s3_upload_image_upload" {
  user       = aws_iam_user.s3_upload.name
  policy_arn = aws_iam_policy.gallformers_image_upload.arn
}

resource "aws_iam_role_policy_attachment" "gallformers_backup_upload" {
  role       = aws_iam_role.gallformers_backup.name
  policy_arn = aws_iam_policy.gallformers_backup_upload.arn
}
