#!/bin/bash

user_id=$(id -u)
logs_folder="/var/logs/roboshop"
logs_file="${logs_folder}/${0}.log"
R="\e[31m"
G="\e[32m"
Y="\e[33m"
N="\e[0m"
domain_name="ashokdevops.shop"
scripts_dir=$( dirname "$(realpath "${0}")")

if [ $user_id -ne 0 ]; then
	echo "Please run this script with sudo access.."
	exit 1
fi

mkdir -p $logs_folder

timestamp() {
	date +"%F %T"
}

validate() {
	if [ $1 -ne 0 ]; then
		echo -e "$(timestamp) [ERROR] ${2}..${R}FAILED${N}" | tee -a $logs_file
	else
		echo -e "$(timestamp) [INFO] ${2}..${G}SUCCESS${N}" | tee -a $logs_file
	fi

}

echo "$(timestamp) [INFO] ===== Script Started Execution =====" | tee -a $logs_file

dnf module disable nodejs -y &>>$logs_file
dnf module enable nodejs:24 -y &>>$logs_file
dnf install nodejs -y &>>$logs_file
validate $? "Installing Node JS Version 24"

id roboshop &>>$logs_file
if [ $? -ne 0 ]; then
	useradd --system --home /app --shell /sbin/nologin --comment "roboshop system user" roboshop &>>$logs_file
	validate $? "Creating System User"
else
	echo "$(timestamp) System user already existing..${Y}SKIPPING${N}"
fi

rm -rf /app
validate $? "Removing Old Code"

mkdir -p /app
validate $? "Creating app directory"

curl -L -o /tmp/catalogue.zip https://raw.githubusercontent.com/daws-92s/roboshop-documentation/refs/heads/main/artifacts/catalogue-v4.zip
validate $? "downloading catalogue"

cd /app
unzip /tmp/catalogue.zip &>>$logs_file
validate $? "unzipping catalogue"

npm install &>>$logs_file
validate $? "installing dependencies"

sed -i "/s/DOMAIN_NAME/$domain_name/g" "$scripts_dir/catalogue.service"
cp "$scripts_dir/catalogue.service" /etc/systemd/system/catalogue.service

systemctl daemon-reload &>>$logs_file
systemctl enable catalogue &>>$logs_file
systemctl start catalogue &>>$logs_file
validate $? "Starting and Enabling Catalogue"

cp "$scripts_dir/mongo.repo" /etc/systemd/system/catalogue.service
validate $? "Adding Mongo Repo"

dnf install mongodb-mongosh -y
validate $? "Installing MongoDB client"

product_count=$(mongosh --host "mongodb.$domain_name" --quiet --eval 'db.getSiblingDB("catalogue").products.countDocuments()' 2>> $logs_file)
validate $? "Connecting to MongoDB"

if [ "$product_count" -eq 0 ]; then
mongosh --host "mongodb.$domain_name" </app/db/master-data.js
validate $? "Loading Products"
else
echo -e "$(timestamp) [INFO] Products are already loaded...${Y}SKIPPING${N}"
fi

systemctl restart catalogue
validate $? "Restarting catalogue"


echo "$(timestamp) [INFO] time taken $SECONDS" | tee -a $logs_file
echo "$(timestamp) [INFO] ===== Script Execution Completed =====" | tee -a $logs_file
