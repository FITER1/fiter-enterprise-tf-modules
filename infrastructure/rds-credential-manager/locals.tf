locals {
  lambda_layer = {
    mysql    = "pymysql.zip"
    postgres = "postgres.zip"
  }

  # Per-engine function runtime and layer compatible runtimes (zip route).
  # mysql is intentionally left on its historical values.
  lambda_runtime = {
    mysql    = "python3.9"
    postgres = "python3.12"
  }
  layer_compatible_runtimes = {
    mysql    = ["python3.11"]
    postgres = ["python3.12"]
  }

  secret_path = coalesce(var.secret_path, "${var.environment}/${var.database_identifier}")

  # Keyed map so differently-typed source_path values (string vs object) never
  # meet in a conditional. postgres ships index.py only: dependencies come from
  # the committed layer, so no pip install runs at plan time.
  zip_source_paths = {
    override = "${path.root}/${var.lambda_source_path}"
    mysql    = "${path.module}/lambdas/mysql"
    postgres = {
      path             = "${path.module}/lambdas/postgres"
      pip_requirements = false
      patterns         = ["!.*", "index\\.py"]
    }
  }
  zip_source_key = var.lambda_source_path != "" ? "override" : var.engine

  defaults = {
    package_type = "Zip"
    handler      = ""
    runtime      = ""
    source_path  = null
    layers       = null
    image_uri    = null
  }

  lambda_type = {
    zip = {
      package_type = "Zip"
      handler      = "index.lambda_handler"
      runtime      = local.lambda_runtime[var.engine]
      source_path  = local.zip_source_paths[local.zip_source_key]
      layers       = [module.pymysql_layer.lambda_layer_arn]
    }
    image = {
      package_type = "Image"
      image_uri    = var.docker_image
    }
  }
}
