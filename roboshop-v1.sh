#!/bin/bash

ami_id="ami-0055977a6e828a4f4"
instance_type="t3.micro"
domain_name="ashokdevops.shop"
hosted_zone_id="Z09689492K8T6SSWVA4P0"

for instance in $@; do
	echo "Instance Created : ${instance}"
done
