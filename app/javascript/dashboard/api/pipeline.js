/* global axios */
import ApiClient from './ApiClient';

class PipelineAPI extends ApiClient {
  constructor() {
    super('pipeline', { accountScoped: true });
  }

  get() {
    return axios.get(this.url);
  }

  move(contactId, stage) {
    return axios.patch(`${this.url}/contacts/${contactId}`, { stage });
  }
}

export default new PipelineAPI();
