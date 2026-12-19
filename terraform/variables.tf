variable "location" {
  description = "Регіон Azure"
  type        = string
  default     = "polandcentral"
}

variable "project_name" {
  description = "Префікс назв ресурсів"
  type        = string
  default     = "planetdrugs"
}

variable "db_admin_user" {
  description = "Логін адміністратора MySQL (пароль генерує Terraform)"
  type        = string
  default     = "drugadmin"
}

variable "alert_email" {
  description = "Адреса для сповіщень і бюджету; задається в terraform.tfvars"
  type        = string
}

variable "budget_amount" {
  description = "Місячний бюджет у валюті підписки"
  type        = number
  default     = 20
}

variable "min_replicas" {
  type    = number
  default = 1
}

variable "max_replicas" {
  type    = number
  default = 4
}

variable "cpu_target_percent" {
  description = "Цільове завантаження процесора для масштабування"
  type        = number
  default     = 60
}

variable "cache_enabled" {
  description = "Кеш GET /drugs/"
  type        = bool
  default     = true
}

variable "github_owner" {
  type    = string
  default = "Maxim-B1"
}

variable "github_repo" {
  type    = string
  default = "lab-1-cloud"
}

variable "github_owner_id" {
  description = "Числовий id власника на GitHub"
  type        = string
  default     = "184235002"
}

variable "github_repo_id" {
  description = "Числовий id репозиторію на GitHub"
  type        = string
  default     = "1501754272"
}
