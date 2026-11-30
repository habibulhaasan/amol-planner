export default function SetupNotice() {
  return (
    <div className="center-screen">
      <div className="login">
        <h1>Firebase সেটআপ বাকি</h1>
        <p>
          প্রজেক্টের রুটে <code>.env.local</code> ফাইল বানিয়ে <code>.env.local.example</code>-এর সব ভ্যারিয়েবল পূরণ করুন, তারপর ডেভ সার্ভার আবার চালু করুন।
        </p>
        <p className="sub">বিস্তারিত: README.md → “Firebase সেটআপ”</p>
      </div>
    </div>
  );
}
