import { useEffect,useState } from "react";
import { Link } from "react-router-dom";
import api,{errorMessage} from "../../services/api";
import {adminService} from "../../services/adminService";
import PageHeader from "../../components/common/PageHeader";
const sections=["Institution","Academics","Attendance","Devices and Bluetooth","Account and security","Notifications","Appearance","Regional preferences","Data and privacy"];
const shortcuts = {
 Academics:[["Classes and academic years","/classes"],["Teaching assignments","/courses"]],
 Attendance:[["Attendance history and corrections","/attendance"],["Reports","/reports"]],
 "Devices and Bluetooth":[["Review registered devices and replacements","/devices"]],
 "Account and security":[["Administrator profile","/profile"],["Change password","/change-password"]],
 Notifications:[["Administrative notifications","/notifications"]],
 "Data and privacy":[["Recent administrative activity","/"],["Attendance exports","/reports"]],
};
export default function SettingsPage(){
 const [section,setSection]=useState("Institution"),[info,setInfo]=useState(null),[message,setMessage]=useState(""),[busy,setBusy]=useState(false);
 const [theme,setTheme]=useState(localStorage.getItem("blumark-theme")||"system");
 const [density,setDensity]=useState(localStorage.getItem("blumark-density")||"comfortable");
 const [clock,setClock]=useState(localStorage.getItem("blumark-clock")||"system");
 useEffect(()=>{adminService.profile().then(r=>setInfo(r.data.institution)).catch(e=>setMessage(errorMessage(e)))},[]);
 async function save(e){e.preventDefault();setBusy(true);setMessage("");try{await api.patch("/admin/institution",{name:info.name,email:info.email||null});setMessage("Institution details saved.");}catch(e){setMessage(errorMessage(e));}finally{setBusy(false);}}
 return <><PageHeader title="Settings" description="Manage your institution and personal preferences."/><div className="grid gap-5 md:grid-cols-[14rem_1fr]"><nav aria-label="Settings categories" className="card space-y-1">{sections.map(s=><button key={s} aria-pressed={section===s} className={`block w-full rounded-lg px-3 py-2 text-left text-sm ${section===s?"bg-teal-50 font-semibold text-teal-900":""}`} onClick={()=>{setSection(s);setMessage("")}}>{s}</button>)}</nav><section className="card"><h2 className="mb-5 font-bold">{section}</h2>
 {section==="Institution" && info && <form onSubmit={save} className="max-w-lg space-y-3"><p>{info.code} · {info.type}</p>{["name","email"].map(key=><label className="label" key={key}>{key==="name"?"Institution name":"Contact email"}<input className="input" required={key==="name"} type={key==="email"?"email":"text"} value={info[key]||""} onChange={e=>setInfo({...info,[key]:e.target.value})}/></label>)}<button disabled={busy} className="btn-primary">Save changes</button></form>}
 {shortcuts[section]?.map(([label,path])=><Link key={path} className="mb-2 block text-brand underline" to={path}>{label}</Link>)}
 {section==="Appearance" && <label>Theme<select className="input mb-4" value={theme} onChange={e=>{setTheme(e.target.value);localStorage.setItem("blumark-theme",e.target.value);document.documentElement.dataset.theme=e.target.value}}>{["system","light","dark"].map(t=><option key={t} value={t}>{t[0].toUpperCase()+t.slice(1)}</option>)}</select></label>}
 {section==="Appearance" && <label>Table density<select className="input" value={density} onChange={e=>{setDensity(e.target.value);localStorage.setItem("blumark-density",e.target.value);document.documentElement.dataset.density=e.target.value}}><option value="comfortable">Comfortable</option><option value="compact">Compact</option></select></label>}
 {section==="Regional preferences" && <label>Activity log time format<select className="input" value={clock} onChange={e=>{setClock(e.target.value);localStorage.setItem("blumark-clock",e.target.value)}}><option value="system">System default</option><option value="12">12-hour</option><option value="24">24-hour</option></select></label>}
 <p role="status">{message}</p></section></div></>;
}