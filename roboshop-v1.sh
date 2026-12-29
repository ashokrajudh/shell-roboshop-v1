#!/bin/bash

ami_id="ami-0055977a6e828a4f4"
instance_type="t3.micro"
domain_name="ashokdevops.shop"
hosted_zone_id="Z09689492K8T6SSWVA4P0"

for instance in $@; do
	echo "Creating Instance : $instance"
	instance_id=$(aws ec2 run-instances \
		--image-id $ami_id \
		--instance-type $instance_type \
		--security-groups "roboshop-common" "roboshop-$instance" \
		--tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=roboshop-$instance}]" \
		--query 'Instances[0].InstanceId' \
		--output text)

	echo "$instance ID :$instance_id"

	if [ $instance != "frontend" ]; then
		IP=$(aws ec2 describe-instances \
			--instance-ids $instance_id \
			--query 'Reservations[*].Instances[*].PrivateIpAddress' \
			--output text)
		r53_record="${instance}.${domain_name}"
	else
		IP=$(aws ec2 describe-instances \
			--instance-ids $instance_id \
			--query 'Reservations[*].Instances[*].PublicIpAddress' \
			--output text)
		r53_record="frontend.${domain_name}"
	fi

	echo "Record : $r53_record"
	#update r53 record
	aws route53 change-resource-record-sets \
		--hosted-zone-id $hosted_zone_id \
		--change-batch '{
    "Comment": "Update A record",
    "Changes": [{
      "Action": "UPSERT",
      "ResourceRecordSet": {
        "Name": "'$r53_record'",
        "Type": "A",
        "TTL": 1,
        "ResourceRecords": [{"Value": "'$IP'"}]
      }
    }]
  }'

	echo "Updated R53 record for $instance"
done
