variable "aws_region" {
  description = "AWS resources will be deployed in this region."
  type        = string
  default     = "us-west-2"
}

variable "instance_ami" {
  description = "The AMI ID for the EC2 instances."
  type        = string
  default     = "ami-03aa99ddf5498ceb9"
}

variable "instance_type" {
  description = "The instance type for the EC2 instances."
  type        = string
  default     = "t3.micro"
}

variable "common_tags" {
  description = "Common tags to apply to all resources."
  type        = map(string)
  default = {
    Environment = "dev"
    Project     = "aws-functions"
    ManagedBy   = "Terraform"
  }
}

variable "monitoring_ip" {
  description = "The IP address of the monitoring server for security group access."
  type        = string
  default     = "1.222.116.186/32"
}

variable "inbound_ports" {
  description = "A list of inbound ports to open in the web security group."
  type        = list(number)
  default     = [22, 80, 443]
}

variable "subnets" {
  description = "A map of subnets to create, defining their properties."
  type = map(object({
    cidr_block                = string
    az                        = string
    is_public                 = bool
    associate_to_public_rt    = bool
  }))
  default = {
    "subnet-a-1" = {
      cidr_block             = "10.0.0.0/20"
      az                     = "us-west-2a"
      is_public              = true
      associate_to_public_rt = true
    },
    "subnet-a-2" = {
      cidr_block             = "10.0.16.0/20"
      az                     = "us-west-2a"
      is_public              = false
      associate_to_public_rt = false
    },
    "subnet-b-1" = {
      cidr_block             = "10.0.32.0/20"
      az                     = "us-west-2b"
      is_public              = true
      associate_to_public_rt = true
    },
    "subnet-b-2" = {
      cidr_block             = "10.0.48.0/20"
      az                     = "us-west-2b"
      is_public              = false
      associate_to_public_rt = false
    }
  }
}