#!/bin/bash

#根目录
path='/usr/app/lib/librespeed-go/bin/'



conf(){
 mkdir -p /usr/app/lib/librespeed-go

 if [ -f /etc/caddy/Caddyfile ] && ! grep -qF "#librespeed-go.sh" /etc/caddy/Caddyfile; then

	 cat << EOF >/usr/app/lib/librespeed-go/librespeed-go.ws.template
	 	#librespeed-go.sh
		handle ROOTPATH {
	    		redir * index-modern.html
		}
		handle SERVERLIST {
	    		header Content-Type application/json
	    		respond "[{\"name\":\"Fly\",\"server\":\".\",\"dlURL\":\"garbage.php\",\"ulURL\":\"empty.php\",\"pingURL\":\"empty.php\",\"getIpURL\":\"getIP.php\"}]"
		}
		handle_path PATH {
	    		reverse_proxy librespeed-golisten:librespeed-goport {
	      			flush_interval -1
	      		}
		}
EOF
	
	 sed -e 's/librespeed-goport/9401/' -e 's/librespeed-golisten/127.0.0.1/'  -e 's:ROOTPATH:'"${PREFIX_PATH}/librespeed-go/"':' -e 's:SERVERLIST:'"${PREFIX_PATH}/librespeed-go/server-list.json"':' -e 's:PATH:'"${PREFIX_PATH}/librespeed-go/*"':' //usr/app/lib/librespeed-go/librespeed-go.ws.template > /usr/app/lib/librespeed-go/librespeed-go.ws
	 awk '/}/ {l=NR} END {if (l > 1) print l-1}' /etc/caddy/Caddyfile | xargs -r -I@ sed -i '@r /usr/app/lib/librespeed-go/librespeed-go.ws' /etc/caddy/Caddyfile
 
 fi 
}
conf

#获取最新版本
get_latest_version(){
 latest_version=`curl --retry 10 --retry-max-time 120 -X HEAD -I --user-agent "Mozilla/5.0 (Macintosh; Intel Mac OS X x.y; rv:42.0) Gecko/20100101 Firefox/42.0" 'https://github.com/librespeed/speedtest-go/releases/latest' -s  | grep -i 'location: ' | awk -F "/" '{print $NF}'  | tr '\r' ' ' | awk '{print $1}'`
 echo $latest_version
}

#运行程序
start(){
    #获取最新版本
    get_latest_version
    #判断文件夹是否存在
    if [ -n "$latest_version" ] && [ ! -d $path$latest_version ]; then
        #下载地址
        download="https://github.com/librespeed/speedtest-go/releases/download/";
        file="/speedtest-go_"${latest_version#v}"_linux_amd64.tar.gz";
        echo $download$latest_version$file
        
        #文件夹不存在
        mkdir -p $path$latest_version
        #下载文件
        curl --retry 10 --retry-max-time 120 -H "Cache-Control: no-cache" -fsSL $download$latest_version$file -o $path$latest_version$file
		if [ $? -ne 0 ] || [ ! -s "$path$latest_version$file" ]; then
    		rm -rf "$path$latest_version"
		fi
        tar xzf $path$latest_version$file -C $path$latest_version/
    fi
	
	if [ -n "$latest_version" ] && [ -d $path$latest_version ]; then
			echo "nohup"	
			#循环删除其他版本
            for vfile in ` ls $path | grep -v $latest_version`
            do
                
                vfilepid=`ps -ef |grep $vfile | grep -v 'grep'  | awk '{print $2}' | tr "\n" " "`
                if [ ! -z "$vfilepid" ]; then  
                    echo $vfilepid
                    kill -9 $vfilepid
                fi 
                rm -fr $path$vfile
            
            done

        if [ -z "`ps -ef | grep $path$latest_version | grep -v 'grep' | awk '{print $2}' | tr "\n" " "`" ]; then
            chmod +x $path$latest_version/speedtest-backend
            nohup env SPEEDTEST_LISTEN_PORT=9401 SPEEDTEST_BIND_ADDRESS=127.0.0.1 SPEEDTEST_DATABASE_TYPE=none $path$latest_version/speedtest-backend &
        fi
        
    fi
}
start


#由于不支持crontab 改用 while
#由于容器长时间无连接会被销毁 有新连接时会被创建
#基本不会通过while进行更新会在每次容器创建时更新
while true
do
    sleep 1d
    echo "start"
    start
    
done

