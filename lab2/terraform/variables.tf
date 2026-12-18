variable "location" {
  description = "Регіон Azure для розгортання"
  type        = string
  default     = "germanywestcentral"
}

variable "project_name" {
  description = "Базовий префікс назв ресурсів"
  type        = string
  default     = "planetdrugs"
}

variable "db_admin_user" {
  description = "Логін адміністратора MySQL"
  type        = string
  default     = "drugadmin"
}

variable "db_admin_password" {
  description = "Пароль адміністратора MySQL"
  type        = string
  sensitive   = true
  default     = "P@ssw0rd2026!Lab"
}

variable "image_tag" {
  description = "Тег Docker-образу в ACR"
  type        = string
  default     = "v1"
}
