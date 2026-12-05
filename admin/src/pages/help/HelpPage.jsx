import { useState } from "react";
import {Link} from "react-router-dom";
import {useAuth} from "../../hooks/useAuth";
import AppLayout from "../../components/layout/AppLayout";
import metadata from "../../../package.json";
const articles = [
 ["Getting started","How does BluMark work?","The admin website manages accounts, teaching assignments and approved phones. Teachers open a session in the Teacher app. Students check in using Bluetooth in the Student app. The teacher saves attendance to the central institution database."],
 ["Administrator guide","Set up an institution","Open Settings and confirm the institution details. Create departments, classes and subjects. Add teachers, then add students and enroll them in classes. In Teaching assignments, select the class, subject and teacher. Add timetable slots, approve student phones, run a session and review Reports."],
 ["Student management","Enroll a student","Open Students and choose Add student. Enter the student number and contact details. Choose the class and save. Use Edit to change enrollment."],
 ["Teacher management","Give a teacher access","Open Teachers and add the teacher’s account and department. Go to Teaching assignments to link that teacher to each class and subject they teach."],
 ["Academic management","Create departments, classes and subjects","Start with Departments. In Classes, choose the department and enter the academic year and division. Add subjects, then use Teaching assignments to connect them."],
 ["Timetable management","Plan weekly lessons","Select a class in Timetable. Choose Add multiple slots, select an assigned teacher and subject for each row, enter the weekday and times, then save. If a class or teacher overlaps, correct the indicated slot and retry."],
 ["Bluetooth attendance","Mark and save attendance","Sign in and register the student phone while online. After approval, the teacher creates an online session and starts broadcasting. Students enable Bluetooth and nearby-device permissions, select the nearby session and check in. Bluetooth transmission can work offline on the student phone. The teacher needs internet to synchronize and save the roster."],
 ["Device registration and replacement","Approve or replace a phone","In Devices, open the pending registration and check the student’s details before choosing Approve. For an account with a different active phone, review the replacement request. Reactivate restores a revoked phone for its owner. Release makes it available for a new registration."],
 ["Study materials","Find class resources","Teachers share materials for their assigned classes in the Teacher app. Students open the materials section in the Student app using their enrolled account."],
 ["Notifications","Send an announcement","Open Notifications, choose New notification, enter a title and message, select the audience and send once."],
 ["Reports","Review attendance","Choose the date range and grouping in Reports. Compare recorded attendance by class, subject or student. Export the displayed results for your records."],
 ["Account and security","Change your password","Use the account menu to change your password. Enter your current password, choose a new password and sign in again."],
 ["Troubleshooting","Why is a session missing?","Check that both phones have Bluetooth enabled and nearby-device permissions. Verify that the teacher’s session is active, the student is enrolled in its class and the phone is approved."],
 ["Application downloads","Install the Student or Teacher app","The Android project version is 1.0.0 (build 1). Ask your institution for its approved signed Android installer for your role. Open the installer, sign in online and grant nearby-device permissions when prompted. A verified public download is currently unavailable here."],
];
export default function HelpPage(){
 const {user}=useAuth();const [query,setQuery]=useState(new URLSearchParams(location.search).get("q")||"");
 const matches=articles.filter(a=>a.join(" ").toLowerCase().includes(query.trim().toLowerCase()));
 const content=<div className="mx-auto max-w-4xl space-y-5"><span className="brand-wordmark"><img src="/images/logo2.png" alt="BluMark" className="h-14 object-contain"/></span><h1 className="text-2xl font-bold">Help &amp; support</h1><input className="input" aria-label="Search articles" placeholder="Search guides and frequently asked questions" value={query} onChange={e=>setQuery(e.target.value)}/><div className="space-y-2">{matches.map(([category,title,body])=><details className="card" key={category}><summary className="cursor-pointer"><span className="text-xs text-slate-600">{category}</span><strong className="ml-2">{title}</strong></summary><p className="mt-3 text-sm leading-6">{body}</p></details>)}{!matches.length && <button onClick={()=>setQuery("")}>No matching articles. Show all guides</button>}</div><p className="text-sm">BluMark Admin {metadata.version} · <a className="underline" href="https://github.com/Shunya-karan/BluMark/issues">Report an issue</a></p>{!user && <Link to="/login">Back to sign in</Link>}</div>;
 return user ? <AppLayout>{content}</AppLayout> : <main className="p-6">{content}</main>;
}
