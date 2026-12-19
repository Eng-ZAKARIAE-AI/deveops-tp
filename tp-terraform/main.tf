terraform {
  required_providers {
    local = {
      source = "hashicorp/local"
    }
  }
}

resource "local_file" "example-local-file" {
  filename = "example-tp.txt"
  content  = "Contenu du fichier de resource local_file !!!"
}


resource "local_file" "var_file"{
  filename = "var.txt"
  content  = var.message
}

variable "message" {
  type = string
  default = "Hello from variable"
}

output "file_path" {
  value = local_file.var_file.filename
}

output "Message" {
  value = "Message from output"
}
