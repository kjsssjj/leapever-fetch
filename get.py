import sys, re, json, urllib.request
def fetch(url):
    req=urllib.request.Request(url, headers={'User-Agent':'Mozilla/5.0'})
    return urllib.request.urlopen(req, timeout=30).read().decode('utf-8','ignore')
html=fetch('https://leapever.com/intro/ios-resign-tool/')
# 找 api.leapever.com 的接口和版本信息
print('APIs:', sorted(set(re.findall(r'https?://api\.leapever\.com[^"\'<> ]*', html)))[:10])
print('gitee?', 'gitee' in html)
for kw in ['version','版本','windows','download','下载']:
    for m in re.finditer(kw, html):
        s=max(0,m.start()-60); print(kw,':',html[s:m.start()+80].replace('\n',' ')[:180]); break
