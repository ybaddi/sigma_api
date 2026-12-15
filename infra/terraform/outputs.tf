output "vms" {
  description = "Adresses des VMs"
  value = {
    for name, vm in aws_instance.vm : name => {
      private_ip = vm.private_ip
      public_ip  = vm.public_ip
    }
  }
}

output "ssh" {
  description = "Commandes de connexion"
  value       = { for name, vm in aws_instance.vm : name => "ssh ubuntu@${vm.public_ip}" }
}
