"""Run on the backend host: python manage.py enroll | revoke DEVICE_ID.

Setup codes are administrator secrets, printed once for secure delivery to an
adult. Do not run this command in CI or store its output in logs.
"""
import argparse
from auth import issue_enrollment, revoke


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("enroll")
    remove = commands.add_parser("revoke")
    remove.add_argument("device_id")
    args = parser.parse_args()
    if args.command == "enroll":
        print(issue_enrollment())
    else:
        print("Revoked" if revoke(args.device_id) else "Unknown device")
