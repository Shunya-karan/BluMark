/** @type {import('tailwindcss').Config} */
export default {
  content: ["./index.html", "./src/**/*.{js,jsx}"],
  theme: {
    extend: {
      colors: { ink: "#0F172A", brand: "#0F766E" },
      boxShadow: { card: "0 8px 28px rgba(15, 52, 52, .08)" },
    },
  },
  plugins: [],
};
