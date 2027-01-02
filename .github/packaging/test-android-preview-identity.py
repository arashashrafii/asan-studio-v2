import importlib.util
import unittest
from pathlib import Path
from unittest.mock import patch
import subprocess

spec=importlib.util.spec_from_file_location("guard",Path(__file__).with_name("verify-android-preview.py"))
guard=importlib.util.module_from_spec(spec)
import sys
sys.modules[spec.name]=guard
spec.loader.exec_module(guard)
A="a"*64
B="b"*64
def signer(d=A,n=1):
    return f"Signer #{n} certificate SHA-256 digest: {d}\n"
def apk(version=4032, package=guard.PACKAGE, name="1.0.0"):
    return f"package: name='{package}' versionCode='{version}' versionName='{name}'\n"
class TestGuard(unittest.TestCase):
    def test_metadata(self):
        self.assertEqual(guard.metadata({"ANDROID_RELEASE_CERT_SHA256":A.upper(),"ANDROID_RELEASE_VERSION_FLOOR":"4031"}),(A,4031))
    def test_missing_metadata(self):
        for fp,floor in [("","4031"),(A,""),("abc","4031"),(A,"0"),(A,"-1"),(A,"2100000000")]:
            with self.subTest(fp=fp,floor=floor), self.assertRaises(ValueError):
                guard.metadata({"ANDROID_RELEASE_CERT_SHA256":fp,"ANDROID_RELEASE_VERSION_FLOOR":floor})
    def test_expected(self):
        self.assertEqual(guard.check(signer(),apk(),A,4031,4032,"1.0.0"),4032)
    def test_build_identity(self):
        self.assertEqual(guard.build_identity({"ANDROID_RELEASE_BUILD_NUMBER":"31","ANDROID_RELEASE_BUILD_NAME":"1.0.0"}),(2031,"1.0.0"))
        for num,name in [("","1.0.0"),("0","1.0.0"),("31",""),("2100000000","1.0.0")]:
            with self.assertRaises(ValueError): guard.build_identity({"ANDROID_RELEASE_BUILD_NUMBER":num,"ANDROID_RELEASE_BUILD_NAME":name})
    def test_wrong_version(self):
        for data in [apk(4033),apk(name="2.0.0")]:
            with self.assertRaises(ValueError): guard.check(signer(),data,A,4031,4032,"1.0.0")
    def test_wrong_signer(self):
        with self.assertRaises(ValueError): guard.check(signer(B),apk(),A,4031,4032,"1.0.0")
    def test_multiple_signers(self):
        with self.assertRaises(ValueError): guard.check(signer()+signer(B,2),apk(),A,4031,4032,"1.0.0")
    def test_missing_signer(self):
        with self.assertRaises(ValueError): guard.check("",apk(),A,4031,4032,"1.0.0")
    def test_wrong_package(self):
        with self.assertRaises(ValueError): guard.check(signer(),apk(package="com.example.other"),A,4031,4032,"1.0.0")
    def test_missing_or_duplicate_package(self):
        for data in ["",apk()+apk()]:
            with self.assertRaises(ValueError): guard.check(signer(),data,A,4031,4032,"1.0.0")
    def test_equal_lower_and_overflow(self):
        for code in [4031,2001,2100000001]:
            with self.subTest(code=code),self.assertRaises(ValueError): guard.check(signer(),apk(code),A,4031,code,"1.0.0")
    @patch("guard.subprocess.run", side_effect=subprocess.CalledProcessError(1, "fake", output="DO_NOT_EXPOSE"))
    def test_tool_failure(self, _):
        with self.assertRaisesRegex(ValueError, "^Android APK verification tool failed$"):
            guard.read_tool(["fake"])
if __name__=="__main__":
    unittest.main()
