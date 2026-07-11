resource "aws_iam_group" "hr" {
  name = "HR-Group"
}

resource "aws_iam_group" "eng" {
  name = "Eng-Group"
}

resource "aws_iam_user" "hr_user" {
  name = "hr-user"
}

resource "aws_iam_user" "eng_user" {
  name = "eng-user"
}

resource "aws_iam_user_group_membership" "hr" {
  user   = aws_iam_user.hr_user.name
  groups = [aws_iam_group.hr.name]
}

resource "aws_iam_user_group_membership" "eng" {
  user   = aws_iam_user.eng_user.name
  groups = [aws_iam_group.eng.name]
}

# Access keys so you can test each identity from the CLI.
resource "aws_iam_access_key" "hr_user" {
  user = aws_iam_user.hr_user.name
}

resource "aws_iam_access_key" "eng_user" {
  user = aws_iam_user.eng_user.name
}