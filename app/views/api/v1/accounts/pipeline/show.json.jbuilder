json.stages @stages do |stage|
  json.key stage[:key]
  json.count stage[:count]
  json.contacts stage[:contacts] do |contact|
    json.partial! 'api/v1/models/contact', formats: [:json], resource: contact
    json.last_conversation @conversations[contact.id]
  end
end
