export const readable = value => String(value || "").replaceAll("_"," ").toLowerCase().replace(/^./,c=>c.toUpperCase());
export const dateTime = value => new Intl.DateTimeFormat(undefined,{dateStyle:"medium",timeStyle:"short",hour12:({"12":true,"24":false})[localStorage.getItem("blumark-clock")]}).format(new Date(value));
