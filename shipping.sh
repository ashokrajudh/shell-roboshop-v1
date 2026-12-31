#!/bin/bash

user_id=$(id -u)
logs_folder="/var/logs/roboshop"
logs_file="${logs_folder}/${0}.log"
R="\e[31m"
G="\e[32m"
Y="\e[33m"
N="\e[0m"
domain_name="ashokdevops.shop"
scripts_dir=$(dirname "$(realpath "${0}")")

if [ "$user_id" -ne 0 ]; then
	echo "Please run this script with sudo access.."
	exit 1
fi

mkdir -p $logs_folder

timestamp() {
	date +"%F %T"
}

validate() {
	if [ "$1" -ne 0 ]; then
		echo -e "$(timestamp) [ERROR] ${2}..${R}FAILED${N}" | tee -a "$logs_file"
	else
		echo -e "$(timestamp) [INFO] ${2}..${G}SUCCESS${N}" | tee -a "$logs_file"
	fi

}

echo "$(timestamp) [INFO] ===== Script Started Execution =====" | tee -a "$logs_file"

dnf module enable maven:3.9 -y &>>"$logs_file"
dnf install maven java-25-openjdk-devel -y &>>"$logs_file"
validate $? "Installing Java and Maven"


alternatives --set java "/usr/lib/jvm/java-25-openjdk/bin/java"
validate $? "Setting Java 25 as default"

echo "export JAVA_HOME=$(dirname $(dirname $(readlink -f /usr/bin/java)))" > /etc/profile.d/java.sh
source /etc/profile.d/java.sh
echo "$JAVA_HOME"
validate $? "Setting JAVA_HOME for Maven"

id roboshop &>> "$logs_file"
if [ "$?" -ne 0 ]; then
	useradd --system --home /app --shell /sbin/nologin --comment "roboshop system user" roboshop &>> "$logs_file"
	validate $? "Creating System User"
else
	echo "$(timestamp) System user already existing..${Y}SKIPPING${N}"
fi

rm -rf /app
validate $? "Removing Old Code"

mkdir -p /app
validate $? "Creating app directory"

curl -L -o /tmp/shipping.zip https://raw.githubusercontent.com/daws-92s/roboshop-documentation/refs/heads/main/artifacts/shipping-v4.zip
validate $? "downloading shipping"

cd /app
unzip /tmp/shipping.zip &>> "$logs_file"
validate $? "unzipping shipping"

mvn clean package
mv target/shipping.jar shipping.jar
validate $? "moving shipping jar file"

sed -i "s/DOMAIN_NAME/$domain_name/g" "$scripts_dir/shipping.service"
cp "$scripts_dir/shipping.service" /etc/systemd/system/shipping.service

dnf install mysql -y &>> "$logs_file"
validate $? "Installing Mysql Client"

count=$(mysql -h "mysql.$domain_name" -u root -pRoboShop@1 your_database -N -B -e "SELECT COUNT(*) FROM cities.cities;" 2>> $logs_file)
if [ -z "$count" ] || [ "$count" -eq 0 ]; then
mysql -h "mysql.$domain_name" -uroot -pRoboShop@1 < /app/db/master-data.sql
validate $? "Load Shipping Data"
else
echo -e "$(timestamp) [INFO] Master Data already loaded...${Y}SKIPPING${N}"
fi

mysql -h "mysql.$domain_name" -uroot -pRoboShop@1 < /app/db/app-user.sql
validate $? "Creating App User"

systemctl daemon-reload &>> $logs_file
systemctl enable shipping &>> $logs_file
systemctl restart shipping &>> $logs_file
validate $? "Starting/Restarting Shipping"

echo "$(timestamp) [INFO] time taken $SECONDS" | tee -a "$logs_file"
echo "$(timestamp) [INFO] ===== Script Execution Completed =====" | tee -a "$logs_file"
