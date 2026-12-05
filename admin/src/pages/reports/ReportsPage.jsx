import {useEffect,useState} from "react";
import api,{errorMessage} from "../../services/api";
import {useAuth} from "../../hooks/useAuth";
import SimpleTable from "../../components/tables/SimpleTable";
import {ErrorState,Loading} from "../../components/common/DataState";
const labels={daily:"Daily trend",monthly:"Monthly trend",class:"Class",subject:"Subject",student:"Student",low:"Students below 75%"};
const headers=["Group","Present","Absent","Late","Excused","Attendance (%)"];
const values=r=>[r.label,r.present,r.absent,r.late,r.excused,r.rate];
function download(rows,format,name){
 const escape=value=>String(value).replaceAll("&","&amp;").replaceAll("<","&lt;").replaceAll(">","&gt;");
 const csv=value=>{let text=String(value);if (/^[=+@\-\t\r]/.test(text))text="'"+text;return '"'+text.replaceAll('"','""')+'"';};
 const excel=format==="xml";
 const file=excel?'<?xml version="1.0"?><?mso-application progid="Excel.Sheet"?><Workbook xmlns="urn:schemas-microsoft-com:office:spreadsheet" xmlns:ss="urn:schemas-microsoft-com:office:spreadsheet"><Worksheet ss:Name="Attendance"><Table>'+rows.map(row=>"<Row>"+row.map(v=>'<Cell><Data ss:Type="'+(typeof v==="number"?"Number":"String")+'">'+escape(v)+'</Data></Cell>').join("")+"</Row>").join("")+"</Table></Worksheet></Workbook>":rows.map(row=>row.map(csv).join(",")).join("\r\n");
 const url=URL.createObjectURL(new Blob([file],{type:excel?"application/xml":"text/csv;charset=utf-8"}));const link=document.createElement("a");link.href=url;link.download=name+"."+format;link.click();setTimeout(()=>URL.revokeObjectURL(url),1000);
}
export default function ReportsPage(){
 const today=new Date().toISOString().slice(0,10);
 const [from,F]=useState(today.slice(0,8)+"01"),[to,T]=useState(today),[group,G]=useState("daily"),[result,R]=useState(null),[err,E]=useState("");
 const {user}=useAuth();const key=[from,to,group].join("|");const rows=result?.key===key?result.rows:null;
 useEffect(()=>{let current=true;E("");if(!from||!to||from>to){E("Choose a valid date range.");return;}api.get("/admin/reports/attendance",{params:{from,to,group}}).then(r=>{if(current)R({key,rows:r.data.rows})}).catch(e=>{if(current)E(errorMessage(e))});return()=>{current=false}},[key]);
 const title=user?.institution?.name||"BluMark";
 return <section id="attendance-report" className="card space-y-5"><span className="brand-wordmark"><img src="/images/logo2.png" alt="BluMark" className="h-12"/></span><h1 className="text-2xl font-bold">Attendance reports</h1><p>{title} · {from} to {to} (UTC)</p>
 <div className="flex flex-wrap gap-3 print:hidden">{[["From",from,F],["To",to,T]].map(([label,value,set])=><label key={label}>{label}<input className="input" type="date" value={value} onChange={e=>set(e.target.value)}/></label>)}<label>Report<select className="input" value={group} onChange={e=>G(e.target.value)}>{Object.entries(labels).map(([key,label])=><option key={key} value={key}>{label}</option>)}</select></label></div>
 <p className="text-sm text-slate-600">{labels[group]} · Completed and expired sessions. Present, late and excused count toward attendance.</p>
 {err?<ErrorState message={err}/>:rows?<><SimpleTable rows={rows} columns={headers.map((label,i)=>({label,render:r=>values(r)[i]}))}/><div className="flex flex-wrap gap-2 print:hidden">{["csv","xml"].map(format=><button className="btn-secondary" key={format} onClick={()=>download([[title],[from,to],[labels[group]],headers,...rows.map(values)],format,"attendance-"+from+"-"+to)}>{format==="xml"?"Export Excel XML":"Export CSV"}</button>)}<button className="btn-secondary" onClick={()=>window.print()}>Print or save PDF</button></div></>:<Loading/>}</section>
}
