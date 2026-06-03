variable "student_ssh_key" {
  description = "Public SSH key of the student"
  type        = string
}

variable "ansible_ssh_key" {
  description = "Public SSH key for ansible user (used by Ansible automation)"
  type        = string
}

variable "teacher_ssh_key" {
  description = "Public SSH key of the teacher"
  type        = string
  default     = ""
}
