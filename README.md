# terraform-aws-cost

![GitHub release (latest SemVer)](https://img.shields.io/github/v/release/tedilabs/terraform-aws-cost?color=blue&sort=semver&style=flat-square)
![GitHub](https://img.shields.io/github/license/tedilabs/terraform-aws-cost?color=blue&style=flat-square)
[![pre-commit](https://img.shields.io/badge/pre--commit-enabled-brightgreen?logo=pre-commit&logoColor=white&style=flat-square)](https://github.com/pre-commit/pre-commit)

Terraform module which creates cost related resources on AWS.

- [budget](./modules/budget)
- [cur-report](./modules/cur-report)
- [elasticache-reserved-instance](./modules/elasticache-reserved-instance)
- [rds-reserved-instance](./modules/rds-reserved-instance)
- [savings-plan](./modules/savings-plan)


## Target AWS Services

Terraform Modules from [this package](https://github.com/tedilabs/terraform-aws-cost) were written to manage the following AWS Services with Terraform.

- **AWS Budgets**
  - Budget (Cost / Usage / RI Utilization / RI Coverage / Savings Plans Utilization / Savings Plans Coverage)
  - Budget Action
- **AWS CUR (Cost and Usage Report)**
  - Report
- **AWS ElastiCache**
  - Reserved Instance
- **AWS RDS (Relational Database Service)**
  - Reserved Instance
- **AWS Savings Plan**
  - Savings Plan


## Usage

### AWS Budgets

```tf
module "budget" {
  source  = "tedilabs/cost/aws//modules/budget"
  version = "~> 0.4.0"

  name      = "example-monthly-cost"
  type      = "COST"
  time_unit = "MONTHLY"


  ## Limit
  limit = {
    amount = 1000
    unit   = "USD"
  }


  ## Notifications
  notifications = [
    {
      type      = "ACTUAL"
      threshold = 80
      emails    = ["finops@example.com"]
    },
    {
      type      = "FORECASTED"
      threshold = 100
      emails    = ["finops@example.com"]
    },
  ]
}
```

### AWS CUR (Cost and Usage Report)

```tf
module "cur_report" {
  source  = "tedilabs/cost/aws//modules/cur-report"
  version = "~> 0.2.0"

  name        = "example-report"


  ## Delivery Options
  time_granularity     = "HOURLY"
  versioning_strategy  = "OVERWRITE_REPORT"
  data_refresh_enabled = true


  ## Delivery Destination
  delivery_s3_bucket = {
    name       = "hello-my-bucket"
    key_prefix = "test/"
    region     = "us-east-1"
  }


  ## Content
  compression_format         = "GZIP"
  additional_schema_elements = ["RESOURCES"]
  additional_artifacts       = ["REDSHIFT", "QUICKSIGHT"]
}
```

### AWS ElastiCache

```tf
module "elasticache_reserved_instance" {
  source  = "tedilabs/cost/aws//modules/elasticache-reserved-instance"
  version = "~> 0.2.0"

  name           = "example-redis-ri"
  instance_count = 1

  offering = {
    type          = "NO_UPFRONT"
    duration      = 1
    product       = "redis"
    instance_type = "cache.t4g.small"
  }
}
```


## Examples

### AWS Budgets

- [Budget: Monthly cost budget with actual and forecasted notifications](./examples/budget-monthly-cost)
- [Budget: Cost budget with a budget action to apply an IAM policy](./examples/budget-with-actions)

### AWS CUR (Cost and Usage Report)

- [CUR Report](./examples/cur-report)

### AWS ElastiCache

- [ElastiCache Reserved Instance: Redis for 1 Year with no upfront](./examples/elasticache-ri-redis-1y-no-upfront)

### AWS RDS (Relational Database Service)

- [RDS Reserved Instance: Aurora MySQL for 1 Year with no upfront](./examples/rds-ri-aurora-mysql-1y-no-upfront)
- [RDS Reserved Instance: PostgreSQL for 3 Year with all upfront](./examples/rds-ri-postgresql-3y-all-upfront)


## Self Promotion

Like this project? Follow the repository on [GitHub](https://github.com/tedilabs/terraform-aws-cost). And if you're feeling especially charitable, follow **[posquit0](https://github.com/posquit0)** on GitHub.


## License

Provided under the terms of the [Apache License](LICENSE).

Copyright © 2023-2026, [Byungjin Park](https://www.posquit0.com).
