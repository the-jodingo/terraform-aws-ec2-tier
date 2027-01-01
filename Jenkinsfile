// Terraform pipeline for the three-tier stack.
//
// Every run: format check, validate, tflint, Checkov, plan.
// ACTION=apply also asks a person to approve the saved plan, then applies it.
//
// Jenkins setup:
//   Plugins:      Pipeline, Git, Credentials Binding, AWS Credentials (CloudBees), Timestamper,
//                 Workspace Cleanup
//   Credentials:  'aws-terraform'  (AWS access key, or run the agent on EC2 with an instance role)
//                 'tf-backend-hcl' (secret file: your backend.hcl)
//                 'tf-tfvars'      (secret file: your terraform.tfvars)
//   Agent tools:  terraform >= 1.10, tflint, checkov

pipeline {
    agent any

    parameters {
        choice(name: 'ACTION', choices: ['plan', 'apply'], description: 'plan only, or plan then apply after approval')
    }

    options {
        timestamps()
        disableConcurrentBuilds()
        timeout(time: 60, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '20'))
    }

    environment {
        TF_IN_AUTOMATION = 'true'
        TF_INPUT         = '0'
    }

    stages {
        stage('Format') {
            steps {
                sh 'terraform fmt -check -recursive'
            }
        }

        stage('Validate') {
            steps {
                // -lockfile=readonly: fail if the committed .terraform.lock.hcl would change.
                sh '''
                    for dir in . bootstrap; do
                        terraform -chdir="$dir" init -backend=false -input=false -lockfile=readonly
                        terraform -chdir="$dir" validate
                    done
                '''
            }
        }

        stage('Test') {
            steps {
                sh 'make test'
            }
        }

        stage('Lint') {
            steps {
                sh 'tflint --init && tflint --recursive'
            }
        }

        stage('Security scan') {
            steps {
                sh 'checkov -d . --framework terraform --config-file .checkov.yaml --compact --quiet'
            }
        }

        stage('Plan') {
            steps {
                withCredentials([
                    [$class: 'AmazonWebServicesCredentialsBinding', credentialsId: 'aws-terraform'],
                    file(credentialsId: 'tf-backend-hcl', variable: 'BACKEND_HCL'),
                    file(credentialsId: 'tf-tfvars', variable: 'TFVARS')
                ]) {
                    sh '''
                        terraform init -reconfigure -backend-config="$BACKEND_HCL"
                        terraform plan -var-file="$TFVARS" -out=tfplan
                        terraform show -no-color tfplan > plan.txt
                    '''
                }
                archiveArtifacts artifacts: 'plan.txt', fingerprint: true
            }
        }

        stage('Approve') {
            when { expression { params.ACTION == 'apply' } }
            steps {
                timeout(time: 30, unit: 'MINUTES') {
                    input message: 'Read plan.txt in the build artifacts. Apply this plan?', ok: 'Apply'
                }
            }
        }

        stage('Apply') {
            when { expression { params.ACTION == 'apply' } }
            steps {
                withCredentials([
                    [$class: 'AmazonWebServicesCredentialsBinding', credentialsId: 'aws-terraform'],
                    file(credentialsId: 'tf-backend-hcl', variable: 'BACKEND_HCL')
                ]) {
                    sh '''
                        terraform init -reconfigure -backend-config="$BACKEND_HCL"
                        terraform apply tfplan
                        terraform output
                    '''
                }
            }
        }
    }

    post {
        always {
            cleanWs()
        }
    }
}
