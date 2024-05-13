use Mix.Config

config :erlexec, user: 'gitlab-runner'
config :erlexec, limit_users: ['gitlab-runner', 'tech']
