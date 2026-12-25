use std::ffi::{CStr,CString,c_char};
use serde::Serialize;
use base64::Engine;
#[derive(Serialize)] struct Server { id:String, country:String, code:String, host:String, speed:u64, ping:u64, config:String, source:String }
#[no_mangle]
pub extern "C" fn parse_vpngate_csv(input:*const c_char)->*mut c_char {
 let result=std::panic::catch_unwind(|| {
  if input.is_null(){return "[]".to_string()}
  let text=unsafe{CStr::from_ptr(input)}.to_string_lossy();
  let clean=text.lines().filter(|line| !line.starts_with('*') && !line.starts_with('#')).collect::<Vec<_>>().join("\n");
  let mut out=Vec::new();
  let mut reader=csv::ReaderBuilder::new().has_headers(false).flexible(true).from_reader(clean.as_bytes());
  for row in reader.records().flatten().take(5000){
   if row.len()<15 {continue}
   let get=|i|row.get(i).unwrap_or("").trim();
   let config=match base64::engine::general_purpose::STANDARD.decode(get(14)){Ok(v)=>v,Err(_)=>continue};
   if config.len()>256_000 {continue}
   let config=match String::from_utf8(config){Ok(v)=>v,Err(_)=>continue};
   if !config.contains("client") || !config.contains("remote "){continue}
   let host=get(1).to_string(); let code=get(6).to_string();
   if host.is_empty() || code.len()!=2 {continue}
   out.push(Server{id:format!("gate:{}:{}",host,get(0)),country:get(5).to_string(),code,host,speed:get(4).parse().unwrap_or(0),ping:get(3).parse().unwrap_or(0),config,source:"VPN Gate".into()});
  }
  serde_json::to_string(&out).unwrap_or_else(|_|"[]".into())
 }).unwrap_or_else(|_|"[]".into());
 CString::new(result).unwrap_or_default().into_raw()
}
#[no_mangle]
pub extern "C" fn vpn_free_string(ptr:*mut c_char){if !ptr.is_null(){unsafe{drop(CString::from_raw(ptr));}}}
