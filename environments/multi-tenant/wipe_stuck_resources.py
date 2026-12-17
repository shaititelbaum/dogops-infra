import boto3
import json
import subprocess

def clear_route53():
    client = boto3.client('route53')
    zone_id = 'Z02929152WKHUPJX1VPHR'
    try:
        res = client.list_resource_record_sets(HostedZoneId=zone_id)
        changes = []
        for record in res['ResourceRecordSets']:
            if record['Type'] not in ['NS', 'SOA']:
                changes.append({
                    'Action': 'DELETE',
                    'ResourceRecordSet': record
                })
        if changes:
            client.change_resource_record_sets(
                HostedZoneId=zone_id,
                ChangeBatch={'Changes': changes}
            )
            print(f"Deleted {len(changes)} records from Route53.")
    except Exception as e:
        print(f"Route53 error: {e}")

def clear_namespace(ns):
    try:
        # Get NS json
        out = subprocess.check_output(['kubectl', 'get', 'ns', ns, '-o', 'json'])
        data = json.loads(out)
        data['spec']['finalizers'] = []
        # Update via finalize subresource using curl and kubectl proxy
        # Alternatively, use kubectl replace --raw
        with open('temp.json', 'w') as f:
            json.dump(data, f)
        subprocess.check_output(['kubectl', 'replace', '--raw', f'/api/v1/namespaces/{ns}/finalize', '-f', 'temp.json'])
        print(f"Cleared finalizers for namespace {ns}")
    except Exception as e:
        print(f"Namespace {ns} clear error: {e}")

if __name__ == "__main__":
    clear_route53()
    clear_namespace('argocd')
